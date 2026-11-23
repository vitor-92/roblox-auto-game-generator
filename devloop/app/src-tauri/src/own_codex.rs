//! Runs the agent on the creator's own ChatGPT account, through the official
//! Codex CLI the creator installed and signed in to (same design as
//! [`crate::own_claude`]).
//!
//! PilotBlox never reads Codex's credentials: it only asks `codex login status`
//! whether someone is signed in. Codex runs `codex exec --json` in an empty
//! scratch folder with a read-only sandbox, its shell, web, image, agent and
//! plugin tools turned off and the creator's own config ignored; the project is
//! reached only through PilotBlox's local MCP server. For game page images,
//! Codex runs with only its image tool on and PilotBlox reads the PNG it saved.

use std::ffi::OsString;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::Duration;

use serde_json::Value;

use crate::own_claude::{ClaudeStatus, SERVER_NAME};

/// The environment variable that carries the MCP server's token to Codex.
pub const TOKEN_ENV: &str = "PILOTBLOX_MCP_TOKEN";

/// OpenAI's page on installing Codex, for runs on the creator's own account.
pub const CODEX_SETUP_PAGE: &str = "https://developers.openai.com/codex/cli";

/// Codex's built-in tools PilotBlox turns off for its runs.
const DISABLED_FEATURES: [&str; 16] = [
    "shell_tool",
    "unified_exec",
    "shell_snapshot",
    "view_image",
    "image_generation",
    "apps",
    "plugins",
    "hooks",
    "skill_search",
    "tool_suggest",
    "sleep_tool",
    "computer_use",
    "browser_use",
    "goals",
    "multi_agent",
    "multi_agent_v2",
];

/// Version numbers of an extension folder like `openai.chatgpt-26.1111.21308-win32-x64`.
fn extension_version(name: &str) -> Option<Vec<u32>> {
    let rest = name.strip_prefix("openai.chatgpt-")?;
    let version = rest.split('-').next()?;
    version.split('.').map(|n| n.parse().ok()).collect()
}

/// Where Codex may be, best first: the program on the PATH, npm's global
/// folder, then the copy bundled with the ChatGPT extension of VS Code (and
/// its forks), newest version first.
pub fn candidates(
    path_var: Option<&std::ffi::OsStr>,
    home: Option<&Path>,
    appdata: Option<&Path>,
) -> Vec<PathBuf> {
    let names: &[&str] = if cfg!(windows) {
        &["codex.exe", "codex.cmd"]
    } else {
        &["codex"]
    };
    let mut out = Vec::new();
    if let Some(path_var) = path_var {
        for dir in std::env::split_paths(path_var) {
            out.extend(names.iter().map(|n| dir.join(n)));
        }
    }
    if let Some(appdata) = appdata {
        out.extend(names.iter().map(|n| appdata.join("npm").join(n)));
    }
    if let Some(home) = home {
        let (platform, exe) = if cfg!(windows) {
            ("windows-x86_64", "codex.exe")
        } else if cfg!(target_os = "macos") {
            ("macos-aarch64", "codex")
        } else {
            ("linux-x86_64", "codex")
        };
        for editor in [".vscode", ".vscode-insiders", ".cursor", ".windsurf"] {
            let Ok(entries) = std::fs::read_dir(home.join(editor).join("extensions")) else {
                continue;
            };
            let mut found: Vec<(Vec<u32>, PathBuf)> = entries
                .flatten()
                .filter_map(|e| {
                    let name = e.file_name().to_string_lossy().into_owned();
                    let version = extension_version(&name)?;
                    Some((version, e.path().join("bin").join(platform).join(exe)))
                })
                .collect();
            found.sort_by(|a, b| b.0.cmp(&a.0));
            out.extend(found.into_iter().map(|(_, p)| p));
        }
    }
    out
}

/// The Codex program on this computer, if any.
pub fn find_codex() -> Option<PathBuf> {
    let home =
        std::env::var_os(if cfg!(windows) { "USERPROFILE" } else { "HOME" }).map(PathBuf::from);
    let appdata = std::env::var_os("APPDATA").map(PathBuf::from);
    candidates(
        std::env::var_os("PATH").as_deref(),
        home.as_deref(),
        appdata.as_deref(),
    )
    .into_iter()
    .find(|p| p.is_file())
}

/// Reads `codex login status`: signed in and how (ChatGPT plan or API key).
/// Codex does not say which ChatGPT plan, so the plan stays unknown.
pub fn parse_login_status(success: bool, text: &str) -> (bool, Option<String>) {
    let lower = text.to_lowercase();
    if !success || lower.contains("not logged in") {
        return (false, None);
    }
    let method = if lower.contains("chatgpt") {
        Some("chatgpt".to_owned())
    } else if lower.contains("api key") {
        Some("api_key".to_owned())
    } else {
        None
    };
    (lower.contains("logged in"), method)
}

/// Looks for Codex and asks it whether someone is signed in.
pub fn status() -> ClaudeStatus {
    let Some(program) = find_codex() else {
        return ClaudeStatus::default();
    };
    let version = {
        let mut cmd = crate::own_claude::command(&program);
        cmd.arg("--version");
        crate::own_claude::output_within(cmd, Duration::from_secs(20))
            .map(|(_, t)| t)
            .and_then(|t| t.split_whitespace().last().map(str::to_owned))
    };
    let mut cmd = crate::own_claude::command(&program);
    cmd.args(["login", "status"]);
    // Codex prints its sign-in status on the error stream.
    let (signed_in, method) =
        crate::own_claude::output_streams_within(cmd, Duration::from_secs(20), true)
            .map(|(ok, t)| parse_login_status(ok, &t))
            .unwrap_or((false, None));
    ClaudeStatus {
        found: true,
        signed_in,
        method,
        plan: None,
        version,
    }
}

/// A path as a TOML basic string (Windows backslashes become forward slashes).
fn toml_path(path: &Path) -> String {
    let text = path.to_string_lossy().replace('\\', "/").replace('"', "");
    format!("\"{text}\"")
}

/// The arguments for one run. The task goes in on stdin; the MCP token in [`TOKEN_ENV`].
pub fn run_args(
    instructions_file: &Path,
    scratch: &Path,
    port: u16,
    model: Option<&str>,
) -> Vec<OsString> {
    let mut args: Vec<OsString> = [
        "exec",
        "--json",
        // Nothing of the run is kept, and the creator's own config, rules and hooks do not apply.
        "--ephemeral",
        "--ignore-user-config",
        "--ignore-rules",
        "--skip-git-repo-check",
        // Codex's own file access is limited to an empty folder it cannot write to.
        "--sandbox",
        "read-only",
    ]
    .iter()
    .map(OsString::from)
    .collect();
    args.push("--cd".into());
    args.push(scratch.into());
    for feature in DISABLED_FEATURES {
        args.push("--disable".into());
        args.push(feature.into());
    }
    let server = format!("mcp_servers.{SERVER_NAME}");
    let config = [
        "agents.enabled=false".to_owned(),
        "skills.bundled.enabled=false".to_owned(),
        "skills.include_instructions=false".to_owned(),
        "memories.use_memories=false".to_owned(),
        "memories.generate_memories=false".to_owned(),
        "web_search=\"disabled\"".to_owned(),
        "approval_policy=\"never\"".to_owned(),
        format!("model_instructions_file={}", toml_path(instructions_file)),
        format!("{server}.url=\"http://127.0.0.1:{port}/mcp\""),
        format!("{server}.bearer_token_env_var=\"{TOKEN_ENV}\""),
        // PilotBlox's tools need no second approval: the risky ones ask on the app's screen.
        format!("{server}.default_tools_approval_mode=\"approve\""),
        // Approvals on the app's screen wait up to 16 minutes.
        format!("{server}.tool_timeout_sec=1200"),
        format!("{server}.startup_timeout_sec=30"),
        format!("{server}.required=true"),
    ];
    for value in config {
        args.push("-c".into());
        args.push(value.into());
    }
    if let Some(model) = model {
        args.push("--model".into());
        args.push(model.into());
    }
    args.push("-".into());
    args
}

/// The arguments when Codex answers one question in JSON (an idea, a score,
/// a card): every built-in tool off, no MCP server, the instructions from a
/// file, the answer shaped by a schema and written to `out_file`.
pub fn json_args(
    instructions_file: &Path,
    scratch: &Path,
    schema_file: &Path,
    out_file: &Path,
) -> Vec<OsString> {
    let mut args: Vec<OsString> = [
        "exec",
        "--ephemeral",
        "--ignore-user-config",
        "--ignore-rules",
        "--skip-git-repo-check",
        "--sandbox",
        "read-only",
    ]
    .iter()
    .map(OsString::from)
    .collect();
    args.push("--cd".into());
    args.push(scratch.into());
    for feature in DISABLED_FEATURES {
        args.push("--disable".into());
        args.push(feature.into());
    }
    for value in [
        "agents.enabled=false".to_owned(),
        "skills.bundled.enabled=false".to_owned(),
        "skills.include_instructions=false".to_owned(),
        "memories.use_memories=false".to_owned(),
        "memories.generate_memories=false".to_owned(),
        "web_search=\"disabled\"".to_owned(),
        "approval_policy=\"never\"".to_owned(),
        format!("model_instructions_file={}", toml_path(instructions_file)),
    ] {
        args.push("-c".into());
        args.push(value.into());
    }
    args.push("--output-schema".into());
    args.push(schema_file.into());
    args.push("--output-last-message".into());
    args.push(out_file.into());
    args.push("-".into());
    args
}

/// Whether an error text from Codex says the plan's usage limit was reached.
pub fn is_limit_text(text: &str) -> bool {
    let lower = text.to_lowercase();
    lower.contains("usage limit")
        || lower.contains("rate limit")
        || lower.contains("hit your limit")
        || lower.contains("too many requests")
        || lower.contains("429")
}

/// The text of an MCP result's content blocks.
pub fn content_text(result: &Value) -> String {
    result
        .get("content")
        .and_then(Value::as_array)
        .map(|parts| {
            parts
                .iter()
                .filter_map(|p| p.get("text").and_then(Value::as_str))
                .collect::<Vec<_>>()
                .join(" ")
        })
        .unwrap_or_default()
}

/// Starts Codex for a run; the caller pipes the task and reads the events.
pub fn command(
    program: &Path,
    instructions_file: &Path,
    scratch: &Path,
    port: u16,
    token: &str,
    model: Option<&str>,
) -> Command {
    let mut cmd = crate::own_claude::command(program);
    cmd.args(run_args(instructions_file, scratch, port, model))
        .current_dir(scratch)
        .env(TOKEN_ENV, token);
    cmd
}

// ---- images on the creator's own ChatGPT plan

/// How long one image may take before PilotBlox gives up on it.
pub const IMAGE_LIMIT: Duration = Duration::from_secs(420);

/// Why an image on the creator's ChatGPT plan did not come back.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ImageFailure {
    NotFound,
    Limit,
    TimedOut,
    NoImage(String),
}

/// The arguments when Codex only makes one image: no MCP server, every
/// built-in tool off except the image tool.
pub fn image_args(scratch: &Path) -> Vec<OsString> {
    let mut args: Vec<OsString> = [
        "exec",
        "--json",
        "--ephemeral",
        "--ignore-user-config",
        "--ignore-rules",
        "--skip-git-repo-check",
        "--sandbox",
        "read-only",
    ]
    .iter()
    .map(OsString::from)
    .collect();
    args.push("--cd".into());
    args.push(scratch.into());
    for feature in DISABLED_FEATURES
        .iter()
        .filter(|f| **f != "image_generation")
    {
        args.push("--disable".into());
        args.push((*feature).into());
    }
    for value in [
        "agents.enabled=false",
        "skills.bundled.enabled=false",
        "skills.include_instructions=false",
        "memories.use_memories=false",
        "memories.generate_memories=false",
        "web_search=\"disabled\"",
        "approval_policy=\"never\"",
    ] {
        args.push("-c".into());
        args.push(value.into());
    }
    args.push("-".into());
    args
}

/// Codex's own folder: `CODEX_HOME`, or `.codex` in the user's home.
pub fn codex_home() -> Option<PathBuf> {
    if let Some(home) = std::env::var_os("CODEX_HOME").filter(|v| !v.is_empty()) {
        return Some(PathBuf::from(home));
    }
    std::env::var_os(if cfg!(windows) { "USERPROFILE" } else { "HOME" })
        .map(|h| PathBuf::from(h).join(".codex"))
}

/// The newest PNG in a folder.
pub fn newest_png(dir: &Path) -> Option<PathBuf> {
    std::fs::read_dir(dir)
        .ok()?
        .filter_map(|e| e.ok())
        .filter(|e| {
            e.path()
                .extension()
                .is_some_and(|x| x.eq_ignore_ascii_case("png"))
        })
        .max_by_key(|e| e.metadata().and_then(|m| m.modified()).ok())
        .map(|e| e.path())
}

/// What `codex exec --json` says about an image run: the thread id (Codex
/// saves the image under `generated_images/<thread>`) and any error.
#[derive(Debug, Default, PartialEq, Eq)]
pub struct ImageRun {
    pub thread: Option<String>,
    pub limit: bool,
    pub error: Option<String>,
}

impl ImageRun {
    pub fn feed(&mut self, line: &str) {
        let Ok(event) = serde_json::from_str::<Value>(line) else {
            return;
        };
        match event.get("type").and_then(Value::as_str).unwrap_or("") {
            "thread.started" => {
                self.thread = event
                    .get("thread_id")
                    .and_then(Value::as_str)
                    .filter(|t| {
                        !t.is_empty()
                            && t.chars()
                                .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_')
                    })
                    .map(str::to_owned);
            }
            "turn.failed" | "error" => {
                let text = event
                    .get("error")
                    .map(|e| e.get("message").unwrap_or(e))
                    .or_else(|| event.get("message"))
                    .map(|v| v.as_str().map_or_else(|| v.to_string(), str::to_owned))
                    .unwrap_or_default();
                self.limit |= is_limit_text(&text);
                self.error = Some(text.chars().take(300).collect());
            }
            _ => {}
        }
    }
}

/// Makes one picture with Codex's image tool on the creator's ChatGPT plan and
/// returns the PNG's bytes. The file Codex saved is removed after reading.
pub fn make_image(prompt: &str, limit: Duration) -> Result<Vec<u8>, ImageFailure> {
    let program = find_codex().ok_or(ImageFailure::NotFound)?;
    let stamp = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_nanos());
    let scratch = std::env::temp_dir().join(format!(
        "pilotblox-codex-image-{}-{stamp}",
        std::process::id()
    ));
    std::fs::create_dir_all(&scratch).map_err(|e| ImageFailure::NoImage(e.to_string()))?;
    let result = run_image(&program, &scratch, prompt, limit);
    let _ = std::fs::remove_dir_all(&scratch);
    result
}

fn run_image(
    program: &Path,
    scratch: &Path,
    prompt: &str,
    limit: Duration,
) -> Result<Vec<u8>, ImageFailure> {
    use std::io::{BufRead, BufReader, Write};
    use std::process::Stdio;

    let mut cmd = crate::own_claude::command(program);
    cmd.args(image_args(scratch))
        .current_dir(scratch)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null());
    let mut child = cmd
        .spawn()
        .map_err(|e| ImageFailure::NoImage(e.to_string()))?;
    if let Some(mut stdin) = child.stdin.take() {
        let _ = stdin.write_all(prompt.as_bytes());
    }
    let stdout = child
        .stdout
        .take()
        .ok_or_else(|| ImageFailure::NoImage("no output".into()))?;
    let reader = std::thread::spawn(move || {
        let mut run = ImageRun::default();
        for line in BufReader::new(stdout).lines().map_while(Result::ok) {
            run.feed(&line);
        }
        run
    });
    let start = std::time::Instant::now();
    loop {
        match child.try_wait() {
            Ok(Some(_)) => break,
            Ok(None) if start.elapsed() < limit => std::thread::sleep(Duration::from_millis(200)),
            _ => {
                let _ = child.kill();
                let _ = child.wait();
                return Err(ImageFailure::TimedOut);
            }
        }
    }
    let run = reader.join().unwrap_or_default();
    if run.limit {
        return Err(ImageFailure::Limit);
    }
    let folder = run
        .thread
        .as_deref()
        .zip(codex_home())
        .map(|(thread, home)| home.join("generated_images").join(thread));
    let file = folder.as_deref().and_then(newest_png).ok_or_else(|| {
        ImageFailure::NoImage(run.error.unwrap_or_else(|| "Codex made no image".into()))
    })?;
    let bytes = std::fs::read(&file).map_err(|e| ImageFailure::NoImage(e.to_string()))?;
    let _ = std::fs::remove_file(&file);
    if let Some(folder) = folder {
        // Removed only when empty.
        let _ = std::fs::remove_dir(folder);
    }
    Ok(bytes)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_codex_on_the_path_first_then_the_newest_extension() {
        let dir = std::env::temp_dir().join(format!("pilotblox-codex-find-{}", std::process::id()));
        let ext = dir.join(".vscode").join("extensions");
        for v in ["26.1111.21308", "26.900.1", "27.1.0"] {
            std::fs::create_dir_all(ext.join(format!("openai.chatgpt-{v}-win32-x64"))).unwrap();
        }
        std::fs::create_dir_all(ext.join("anthropic.claude-code-2.1.330-win32-x64")).unwrap();
        let path_dir = dir.join("bin");
        let list = candidates(Some(path_dir.as_os_str()), Some(&dir), None);
        assert!(list[0].starts_with(&path_dir));
        let versions: Vec<String> = list
            .iter()
            .filter_map(|p| p.to_str())
            .filter(|p| p.contains("openai.chatgpt-"))
            .map(|p| {
                p.split("openai.chatgpt-")
                    .nth(1)
                    .unwrap()
                    .split('-')
                    .next()
                    .unwrap()
                    .to_owned()
            })
            .collect();
        assert_eq!(versions, ["27.1.0", "26.1111.21308", "26.900.1"]);
        assert!(
            !list
                .iter()
                .any(|p| p.to_string_lossy().contains("claude-code"))
        );
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn login_status_keeps_only_whether_and_how() {
        assert_eq!(
            parse_login_status(true, "Logged in using ChatGPT\n"),
            (true, Some("chatgpt".into()))
        );
        assert_eq!(
            parse_login_status(true, "Logged in using an API key - sk-***"),
            (true, Some("api_key".into()))
        );
        assert_eq!(parse_login_status(false, "Not logged in"), (false, None));
        assert_eq!(parse_login_status(true, "Not logged in"), (false, None));
    }

    #[test]
    fn arguments_turn_off_codexs_own_tools_and_config() {
        let args: Vec<String> = run_args(
            Path::new(r"C:\data\run\instructions.md"),
            Path::new(r"C:\data\run\scratch"),
            5123,
            None,
        )
        .into_iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
        let after = |flag: &str| args[args.iter().position(|a| a == flag).unwrap() + 1].clone();
        assert_eq!(args[0], "exec");
        assert_eq!(after("--sandbox"), "read-only");
        assert_eq!(after("--cd"), r"C:\data\run\scratch");
        for flag in [
            "--json",
            "--ephemeral",
            "--ignore-user-config",
            "--ignore-rules",
        ] {
            assert!(args.contains(&flag.to_owned()), "{flag}");
        }
        for feature in [
            "shell_tool",
            "unified_exec",
            "apps",
            "plugins",
            "multi_agent",
        ] {
            assert!(
                args.windows(2)
                    .any(|w| w[0] == "--disable" && w[1] == feature),
                "{feature}"
            );
        }
        let has = |value: &str| args.windows(2).any(|w| w[0] == "-c" && w[1] == value);
        assert!(has("web_search=\"disabled\""));
        assert!(has("approval_policy=\"never\""));
        assert!(has(
            "model_instructions_file=\"C:/data/run/instructions.md\""
        ));
        assert!(has(
            "mcp_servers.pilotblox.url=\"http://127.0.0.1:5123/mcp\""
        ));
        assert!(has(
            "mcp_servers.pilotblox.bearer_token_env_var=\"PILOTBLOX_MCP_TOKEN\""
        ));
        assert!(has(
            "mcp_servers.pilotblox.default_tools_approval_mode=\"approve\""
        ));
        assert!(!args.contains(&"--model".to_owned()));
        assert_eq!(args.last().unwrap(), "-");
        // The token never goes on the command line.
        assert!(!args.iter().any(|a| a.contains("Bearer")));
    }

    #[test]
    fn tells_a_plan_limit_from_other_errors() {
        assert!(is_limit_text(
            "You've hit your usage limit. Try again in 3 hours."
        ));
        assert!(is_limit_text(
            "exceeded retry limit, last status: 429 Too Many Requests"
        ));
        assert!(!is_limit_text("stream disconnected before completion"));
    }

    #[test]
    fn json_answers_have_no_tools_and_a_schema() {
        let args: Vec<String> = json_args(
            Path::new("i.md"),
            Path::new("scratch"),
            Path::new("s.json"),
            Path::new("o.json"),
        )
        .into_iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
        let after = |flag: &str| args[args.iter().position(|a| a == flag).unwrap() + 1].clone();
        assert_eq!(after("--output-schema"), "s.json");
        assert_eq!(after("--output-last-message"), "o.json");
        assert_eq!(after("--sandbox"), "read-only");
        assert!(args.contains(&"model_instructions_file=\"i.md\"".to_owned()));
        assert!(!args.iter().any(|a| a.contains("mcp_servers")));
        assert!(
            DISABLED_FEATURES
                .iter()
                .all(|f| args.windows(2).any(|w| w[0] == "--disable" && w[1] == *f))
        );
    }

    #[test]
    fn image_runs_keep_only_the_image_tool() {
        let args: Vec<String> = image_args(Path::new(r"C:\data\scratch"))
            .into_iter()
            .map(|a| a.to_string_lossy().into_owned())
            .collect();
        assert_eq!(args[0], "exec");
        assert!(args.iter().any(|a| a == "shell_tool"));
        assert!(!args.iter().any(|a| a == "image_generation"));
        assert!(!args.iter().any(|a| a.contains("mcp_servers")));
        assert_eq!(args.last().map(String::as_str), Some("-"));
    }

    #[test]
    fn image_run_reads_the_thread_and_the_plan_limit() {
        let mut run = ImageRun::default();
        run.feed(r#"{"type":"thread.started","thread_id":"01a2-dda3"}"#);
        run.feed(r#"{"type":"item.completed","item":{"type":"agent_message","text":"DONE"}}"#);
        assert_eq!(run.thread.as_deref(), Some("01a2-dda3"));
        assert!(!run.limit);
        run.feed(r#"{"type":"turn.failed","error":{"message":"You've hit your usage limit."}}"#);
        assert!(run.limit);
        let mut odd = ImageRun::default();
        odd.feed(r#"{"type":"thread.started","thread_id":"../../etc"}"#);
        assert_eq!(odd.thread, None);
    }

    #[test]
    fn newest_png_picks_the_last_image() {
        let dir = std::env::temp_dir().join(format!("pilotblox-png-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        std::fs::write(dir.join("a.png"), b"1").unwrap();
        std::thread::sleep(Duration::from_millis(30));
        std::fs::write(dir.join("b.png"), b"2").unwrap();
        std::fs::write(dir.join("c.txt"), b"3").unwrap();
        assert_eq!(newest_png(&dir).unwrap().file_name().unwrap(), "b.png");
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    #[ignore = "needs Codex installed and signed in on this computer"]
    fn real_codex_status_reads_the_sign_in() {
        let status = status();
        assert!(status.found && status.signed_in, "{status:?}");
    }

    #[test]
    #[ignore = "makes a real image on the signed-in ChatGPT plan"]
    fn real_codex_makes_an_image() {
        let png = make_image(
            "Call the image_gen tool exactly once to make the picture below, then reply with one word: DONE.\nSquare (1:1).\nA cute green frog game icon, bright background, no text.",
            IMAGE_LIMIT,
        )
        .unwrap();
        assert!(png.starts_with(b"\x89PNG\r\n\x1a\n"));
    }
}
