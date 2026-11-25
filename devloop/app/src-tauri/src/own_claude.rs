//! Runs the agent on the creator's own AI account (decision 13, reopened
//! 2026-11-22): Claude Code here, Codex through [`crate::own_codex`].
//!
//! The app runs the official, unmodified `claude` program the creator
//! installed and signed in to, in the game's folder. PilotBlox never touches
//! the creator's Claude credentials: it only asks `claude auth status` whether
//! someone is signed in. The server hands out the instructions and the tool
//! list and records the progress; the tools themselves run here, through a
//! local MCP server ([`crate::own_mcp`]) backed by the same executor as the
//! bridge. Claude Code's own tools (shell, file editing) are turned off, so
//! everything stays inside the project folder.

use std::collections::{HashMap, HashSet};
use std::ffi::OsString;
use std::io::{BufRead, BufReader, Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::mpsc;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use serde::Serialize;
use serde_json::{Value, json};

/// The MCP server's name: Claude Code sees the tools as `mcp__pilotblox__<tool>`.
pub const SERVER_NAME: &str = "pilotblox";
const TOOL_PREFIX: &str = "mcp__pilotblox__";
/// Tools only PilotBlox's server answers.
pub const SERVER_TOOLS: [&str; 3] = ["game_metrics", "decline_request", "find_sound"];
/// Most characters of one tool result given to the model (as on the server).
pub const MAX_RESULT_CHARS: usize = 30_000;
/// How long a tool call may take before Claude Code gives up (approvals wait up to 16 minutes).
const MCP_TOOL_TIMEOUT_MS: &str = "1200000";

// ---- finding Claude Code

/// Version numbers of an extension folder like `anthropic.claude-code-2.1.330-win32-x64`.
fn extension_version(name: &str) -> Option<Vec<u32>> {
    let rest = name.strip_prefix("anthropic.claude-code-")?;
    let version = rest.split('-').next()?;
    version.split('.').map(|n| n.parse().ok()).collect()
}

/// Where Claude Code may be, best first: the program on the PATH, the native
/// installer's folder, npm's global folder, then the copy bundled with the
/// VS Code extension (and its forks), newest version first.
pub fn candidates(
    path_var: Option<&std::ffi::OsStr>,
    home: Option<&Path>,
    appdata: Option<&Path>,
) -> Vec<PathBuf> {
    let names: &[&str] = if cfg!(windows) {
        &["claude.exe", "claude.cmd"]
    } else {
        &["claude"]
    };
    let mut out = Vec::new();
    if let Some(path_var) = path_var {
        for dir in std::env::split_paths(path_var) {
            out.extend(names.iter().map(|n| dir.join(n)));
        }
    }
    if let Some(home) = home {
        out.extend(
            names
                .iter()
                .map(|n| home.join(".local").join("bin").join(n)),
        );
        out.extend(
            names
                .iter()
                .map(|n| home.join(".claude").join("local").join(n)),
        );
    }
    if let Some(appdata) = appdata {
        out.extend(names.iter().map(|n| appdata.join("npm").join(n)));
    }
    if let Some(home) = home {
        let exe = if cfg!(windows) {
            "claude.exe"
        } else {
            "claude"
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
                    Some((
                        version,
                        e.path().join("resources").join("native-binary").join(exe),
                    ))
                })
                .collect();
            found.sort_by(|a, b| b.0.cmp(&a.0));
            out.extend(found.into_iter().map(|(_, p)| p));
        }
    }
    out
}

/// The Claude Code program on this computer, if any.
pub fn find_claude() -> Option<PathBuf> {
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

pub(crate) fn command(program: &Path) -> Command {
    let mut cmd = Command::new(program);
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        // No console window flashing over the app.
        cmd.creation_flags(0x0800_0000);
    }
    cmd
}

/// What the app shows about the creator's Claude Code: found, signed in, which plan.
/// Never the e-mail or anything else from the account.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ClaudeStatus {
    pub found: bool,
    pub signed_in: bool,
    /// "claude.ai" (a Pro or Max plan) or "api_key" style values, as Claude Code reports them.
    pub method: Option<String>,
    pub plan: Option<String>,
    pub version: Option<String>,
}

/// Reads `claude auth status --json`, keeping only what the app shows.
pub fn parse_auth_status(text: &str) -> (bool, Option<String>, Option<String>) {
    let Ok(v) = serde_json::from_str::<Value>(text.trim()) else {
        return (false, None, None);
    };
    let s = |k: &str| {
        v.get(k)
            .and_then(Value::as_str)
            .map(|s| s.chars().take(40).collect::<String>())
    };
    (
        v.get("loggedIn").and_then(Value::as_bool) == Some(true),
        s("authMethod"),
        s("planTier").or_else(|| s("subscriptionType")),
    )
}

/// Runs a short command and returns whether it succeeded and its output, or `None` after `limit`.
pub(crate) fn output_within(cmd: Command, limit: Duration) -> Option<(bool, String)> {
    output_streams_within(cmd, limit, false)
}

/// Like [`output_within`], with the error stream after the output when
/// `with_stderr` is set (`codex login status` answers on the error stream).
pub(crate) fn output_streams_within(
    mut cmd: Command,
    limit: Duration,
    with_stderr: bool,
) -> Option<(bool, String)> {
    let mut child = cmd
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(if with_stderr {
            Stdio::piped()
        } else {
            Stdio::null()
        })
        .spawn()
        .ok()?;
    let mut stdout = child.stdout.take()?;
    let stderr = child.stderr.take();
    let reader = std::thread::spawn(move || {
        let mut text = String::new();
        let _ = stdout.read_to_string(&mut text);
        if let Some(mut stderr) = stderr {
            let mut more = String::new();
            let _ = stderr.read_to_string(&mut more);
            text.push('\n');
            text.push_str(&more);
        }
        text
    });
    let start = Instant::now();
    let success = loop {
        match child.try_wait() {
            Ok(Some(status)) => break status.success(),
            Ok(None) if start.elapsed() < limit => std::thread::sleep(Duration::from_millis(50)),
            _ => {
                let _ = child.kill();
                let _ = child.wait();
                return None;
            }
        }
    };
    reader.join().ok().map(|text| (success, text))
}

/// Looks for Claude Code and asks it whether someone is signed in.
pub fn status() -> ClaudeStatus {
    let Some(program) = find_claude() else {
        return ClaudeStatus::default();
    };
    let version = {
        let mut cmd = command(&program);
        cmd.arg("--version");
        output_within(cmd, Duration::from_secs(20))
            .and_then(|(_, t)| t.split_whitespace().next().map(str::to_owned))
    };
    let mut cmd = command(&program);
    cmd.args(["auth", "status", "--json"]);
    let (signed_in, method, plan) = output_within(cmd, Duration::from_secs(20))
        .map(|(_, t)| parse_auth_status(&t))
        .unwrap_or((false, None, None));
    ClaudeStatus {
        found: true,
        signed_in,
        method,
        plan,
        version,
    }
}

// ---- one run

/// Which of the creator's AI programs runs the agent.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Provider {
    #[default]
    Claude,
    Codex,
}

impl Provider {
    pub fn as_str(self) -> &'static str {
        match self {
            Provider::Claude => "claude",
            Provider::Codex => "codex",
        }
    }

    pub fn parse(text: &str) -> Option<Provider> {
        match text.trim() {
            // "own" is what 0.1.19 to 0.1.22 wrote for Claude.
            "claude" | "own" => Some(Provider::Claude),
            "codex" => Some(Provider::Codex),
            _ => None,
        }
    }

    fn label(self) -> &'static str {
        match self {
            Provider::Claude => "Claude Code",
            Provider::Codex => "Codex",
        }
    }
}

/// The arguments for one run. The task goes in on stdin, so its length never matters.
pub fn run_args(
    system_file: &Path,
    mcp_file: &Path,
    max_turns: u32,
    model: Option<&str>,
) -> Vec<OsString> {
    let mut args: Vec<OsString> = [
        "-p",
        "--output-format",
        "stream-json",
        "--verbose",
        // None of Claude Code's own tools: only PilotBlox's, which stay inside the project.
        "--tools",
        "",
        "--allowedTools",
        &format!("mcp__{SERVER_NAME}"),
        "--strict-mcp-config",
        // The creator's own Claude Code settings and hooks do not apply to PilotBlox's runs.
        "--setting-sources",
        "",
        "--no-session-persistence",
        "--max-turns",
        &max_turns.to_string(),
    ]
    .iter()
    .map(OsString::from)
    .collect();
    args.push("--system-prompt-file".into());
    args.push(system_file.into());
    args.push("--mcp-config".into());
    args.push(mcp_file.into());
    if let Some(model) = model {
        args.push("--model".into());
        args.push(model.into());
    }
    args
}

/// The MCP configuration that points Claude Code at this run's local server.
pub fn mcp_config(port: u16, token: &str) -> Value {
    json!({ "mcpServers": { SERVER_NAME: {
        "type": "http",
        "url": format!("http://127.0.0.1:{port}/mcp"),
        "headers": { "Authorization": format!("Bearer {token}") },
    } } })
}

/// A tool's reply as the model reads it: the output as JSON, or `code: message`, cut like on the server.
pub fn tool_text(reply: &Value) -> (bool, String) {
    let ok = reply.get("ok").and_then(Value::as_bool) == Some(true);
    let text = if ok {
        reply
            .get("output")
            .cloned()
            .unwrap_or(Value::Null)
            .to_string()
    } else {
        let error = reply.get("error").cloned().unwrap_or(Value::Null);
        format!(
            "{}: {}",
            error.get("code").and_then(Value::as_str).unwrap_or("error"),
            error.get("message").and_then(Value::as_str).unwrap_or("")
        )
    };
    if text.chars().count() <= MAX_RESULT_CHARS {
        return (ok, text);
    }
    let cut: String = text.chars().take(MAX_RESULT_CHARS).collect();
    let more = text.chars().count() - MAX_RESULT_CHARS;
    (
        ok,
        format!(
            "{cut}\n[PilotBlox cut this result: {more} more characters. Search for what you need, or list and read smaller files.]"
        ),
    )
}

/// How a run ended, in the server's words.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Outcome {
    Done,
    Failed,
    Stopped,
    ClaudeLimit,
    CodexLimit,
    MaxTurns,
}

impl Outcome {
    pub fn as_str(self) -> &'static str {
        match self {
            Outcome::Done => "done",
            Outcome::Failed => "failed",
            Outcome::Stopped => "stopped",
            Outcome::ClaudeLimit => "claude_limit",
            Outcome::CodexLimit => "codex_limit",
            Outcome::MaxTurns => "max_turns",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Call {
    pub name: String,
    pub ok: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub code: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub path: Option<String>,
}

/// Follows Claude Code's stream-json output and keeps what the server records.
#[derive(Debug, Default)]
pub struct Tracker {
    provider: Provider,
    messages: HashSet<String>,
    pub calls: Vec<Call>,
    pending: HashMap<String, usize>,
    pub final_text: String,
    result: Option<Outcome>,
    limited: bool,
    /// Something new since the last report.
    pub changed: bool,
}

impl Tracker {
    pub fn new(provider: Provider) -> Tracker {
        Tracker {
            provider,
            ..Tracker::default()
        }
    }

    /// Takes one line of output; anything that is not a known event is ignored.
    pub fn feed(&mut self, line: &str) {
        let Ok(event) = serde_json::from_str::<Value>(line.trim()) else {
            return;
        };
        if self.provider == Provider::Codex {
            self.feed_codex(&event);
            return;
        }
        let blocks = |e: &Value| {
            e.get("message")
                .and_then(|m| m.get("content"))
                .and_then(Value::as_array)
                .cloned()
                .unwrap_or_default()
        };
        match event.get("type").and_then(Value::as_str) {
            Some("assistant") => {
                if let Some(id) = event
                    .get("message")
                    .and_then(|m| m.get("id"))
                    .and_then(Value::as_str)
                {
                    self.messages.insert(id.to_owned());
                }
                for block in blocks(&event) {
                    if block.get("type").and_then(Value::as_str) != Some("tool_use") {
                        continue;
                    }
                    let name = block.get("name").and_then(Value::as_str).unwrap_or("");
                    let path = block
                        .get("input")
                        .and_then(|i| i.get("path"))
                        .and_then(Value::as_str)
                        .map(|p| p.chars().take(200).collect());
                    self.calls.push(Call {
                        name: name.strip_prefix(TOOL_PREFIX).unwrap_or(name).to_owned(),
                        ok: true,
                        code: None,
                        path,
                    });
                    if let Some(id) = block.get("id").and_then(Value::as_str) {
                        self.pending.insert(id.to_owned(), self.calls.len() - 1);
                    }
                }
                self.changed = true;
            }
            Some("user") => {
                for block in blocks(&event) {
                    if block.get("type").and_then(Value::as_str) != Some("tool_result") {
                        continue;
                    }
                    let Some(index) = block
                        .get("tool_use_id")
                        .and_then(Value::as_str)
                        .and_then(|id| self.pending.remove(id))
                    else {
                        continue;
                    };
                    if block.get("is_error").and_then(Value::as_bool) == Some(true) {
                        let text = match block.get("content") {
                            Some(Value::String(s)) => s.clone(),
                            Some(Value::Array(parts)) => parts
                                .iter()
                                .filter_map(|p| p.get("text").and_then(Value::as_str))
                                .collect::<Vec<_>>()
                                .join(" "),
                            _ => String::new(),
                        };
                        self.calls[index].ok = false;
                        self.calls[index].code = error_code(&text);
                    }
                }
                self.changed = true;
            }
            Some("rate_limit_event") => {
                let status = event
                    .get("rate_limit_info")
                    .and_then(|i| i.get("status"))
                    .and_then(Value::as_str);
                if status == Some("rejected") {
                    self.limited = true;
                }
            }
            Some("result") => {
                let text = event.get("result").and_then(Value::as_str).unwrap_or("");
                let is_error = event.get("is_error").and_then(Value::as_bool) == Some(true);
                let subtype = event.get("subtype").and_then(Value::as_str).unwrap_or("");
                let lower = text.to_lowercase();
                let limit_text = lower.contains("limit")
                    && (lower.contains("usage")
                        || lower.contains("hit")
                        || lower.contains("reset"));
                self.result = Some(if subtype == "error_max_turns" {
                    Outcome::MaxTurns
                } else if is_error
                    && (self.limited
                        || limit_text
                        || event.get("api_error_status") == Some(&json!(429)))
                {
                    Outcome::ClaudeLimit
                } else if is_error || subtype != "success" {
                    Outcome::Failed
                } else {
                    Outcome::Done
                });
                self.final_text = text.chars().take(8_000).collect();
                self.changed = true;
            }
            _ => {}
        }
    }

    /// Follows `codex exec --json`: MCP tool calls, messages and how the turn ended.
    fn feed_codex(&mut self, event: &Value) {
        let item = event.get("item").unwrap_or(&Value::Null);
        let item_id = item
            .get("id")
            .and_then(Value::as_str)
            .unwrap_or("")
            .to_owned();
        let item_type = item.get("type").and_then(Value::as_str);
        match (event.get("type").and_then(Value::as_str), item_type) {
            (Some("item.started"), Some("mcp_tool_call")) => {
                let path = item
                    .get("arguments")
                    .and_then(|a| a.get("path"))
                    .and_then(Value::as_str)
                    .map(|p| p.chars().take(200).collect());
                self.messages.insert(item_id.clone());
                self.calls.push(Call {
                    name: item
                        .get("tool")
                        .and_then(Value::as_str)
                        .unwrap_or("")
                        .to_owned(),
                    ok: true,
                    code: None,
                    path,
                });
                self.pending.insert(item_id, self.calls.len() - 1);
                self.changed = true;
            }
            (Some("item.completed"), Some("mcp_tool_call")) => {
                let Some(index) = self.pending.remove(&item_id) else {
                    return;
                };
                let error = item
                    .get("error")
                    .and_then(|e| e.get("message"))
                    .and_then(Value::as_str);
                let result = item.get("result").unwrap_or(&Value::Null);
                let failed = error.is_some()
                    || item.get("status").and_then(Value::as_str) == Some("failed")
                    || result.get("is_error").and_then(Value::as_bool) == Some(true)
                    || result.get("isError").and_then(Value::as_bool) == Some(true);
                if failed {
                    let text = error
                        .map(str::to_owned)
                        .unwrap_or_else(|| crate::own_codex::content_text(result));
                    self.calls[index].ok = false;
                    self.calls[index].code = error_code(&text);
                }
                self.changed = true;
            }
            (Some("item.completed"), Some("agent_message")) => {
                let text = item.get("text").and_then(Value::as_str).unwrap_or("");
                self.messages.insert(item_id);
                self.final_text = text.chars().take(8_000).collect();
                self.changed = true;
            }
            (Some("turn.completed"), _) => {
                self.result = Some(if self.limited {
                    Outcome::CodexLimit
                } else {
                    Outcome::Done
                });
                self.changed = true;
            }
            (Some(kind @ ("turn.failed" | "error")), _) => {
                let text = event
                    .get("error")
                    .and_then(|e| e.get("message"))
                    .or_else(|| event.get("message"))
                    .and_then(Value::as_str)
                    .unwrap_or("");
                if crate::own_codex::is_limit_text(text) {
                    self.limited = true;
                }
                if kind == "turn.failed" {
                    self.result = Some(if self.limited {
                        Outcome::CodexLimit
                    } else {
                        Outcome::Failed
                    });
                }
                if !text.is_empty() {
                    self.final_text = text.chars().take(8_000).collect();
                }
                self.changed = true;
            }
            _ => {}
        }
    }

    /// How the run ended once the program exited.
    pub fn outcome(&self) -> Outcome {
        let limit = match self.provider {
            Provider::Claude => Outcome::ClaudeLimit,
            Provider::Codex => Outcome::CodexLimit,
        };
        match self.result {
            Some(outcome) => outcome,
            None if self.limited => limit,
            None => Outcome::Failed,
        }
    }

    /// The progress the server records.
    pub fn report(&self) -> Value {
        json!({
            "iterations": self.messages.len(),
            "toolCalls": self.calls.iter().rev().take(500).rev().collect::<Vec<_>>(),
            "finalText": self.final_text,
        })
    }
}

/// The `code` of a tool error written as `code: message`.
fn error_code(text: &str) -> Option<String> {
    text.split_once(':')
        .map(|(c, _)| c.trim())
        .filter(|c| {
            !c.is_empty() && c.len() <= 40 && c.bytes().all(|b| b.is_ascii_lowercase() || b == b'_')
        })
        .map(str::to_owned)
}

/// Runs a run asked to stop by the creator (Stop on the agent card).
static STOP_REQUESTS: Mutex<Vec<String>> = Mutex::new(Vec::new());

pub fn request_stop(id: &str) {
    if let Ok(mut ids) = STOP_REQUESTS.lock() {
        ids.push(id.to_owned());
    }
}

fn stop_requested(id: &str) -> bool {
    STOP_REQUESTS
        .lock()
        .map(|ids| ids.iter().any(|i| i == id))
        .unwrap_or(false)
}

fn forget_stop(id: &str) {
    if let Ok(mut ids) = STOP_REQUESTS.lock() {
        ids.retain(|i| i != id);
    }
}

/// What the app needs from the rest of itself during a run.
pub trait Host: Send + Sync {
    /// An authenticated POST to PilotBlox's server.
    fn post(&self, path: &str, body: Value) -> Result<Value, String>;
    /// Runs one of the app's tools (the bridge's executor): `{ id, tool, input }` in, `{ id, ok, ... }` out.
    fn tool(&self, raw: &str) -> String;
}

/// A run the server accepted.
pub struct Started {
    pub id: String,
    pub system: String,
    pub tools: Vec<Value>,
    pub max_turns: u32,
    /// A model alias the server picked (`opus`, `sonnet`...); none leaves the creator's default.
    pub model: Option<String>,
}

impl Started {
    pub fn from_reply(reply: &Value) -> Option<Started> {
        let id = reply.get("id")?.as_str()?.to_owned();
        let system = reply.get("system")?.as_str()?.to_owned();
        let tools = reply
            .get("tools")?
            .as_array()?
            .iter()
            .filter_map(|t| {
                Some(json!({
                    "name": t.get("name")?.as_str()?,
                    "description": t.get("description").and_then(Value::as_str).unwrap_or(""),
                    "inputSchema": t.get("inputSchema").cloned().unwrap_or(json!({ "type": "object" })),
                }))
            })
            .collect();
        let max_turns = reply
            .get("maxTurns")
            .and_then(Value::as_u64)
            .map(|n| n.clamp(1, 500) as u32)
            .unwrap_or(40);
        let model = reply
            .get("model")
            .and_then(Value::as_str)
            .filter(|m| {
                !m.is_empty()
                    && m.len() <= 60
                    && m.bytes()
                        .all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'.')
            })
            .map(str::to_owned);
        Some(Started {
            id,
            system,
            tools,
            max_turns,
            model,
        })
    }
}

fn random_token() -> String {
    let mut bytes = [0u8; 32];
    let _ = ring::rand::SecureRandom::fill(&ring::rand::SystemRandom::new(), &mut bytes);
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

/// Runs one session to the end and reports it; never panics. `work_dir` holds
/// this run's instruction and MCP files, removed when it ends.
pub fn run(
    host: Arc<dyn Host>,
    provider: Provider,
    program: &Path,
    project: &Path,
    work_dir: &Path,
    started: &Started,
    task: &str,
) {
    let id = started.id.clone();
    let mut tracker = Tracker::new(provider);
    let outcome = match drive(
        host.clone(),
        provider,
        program,
        project,
        work_dir,
        started,
        task,
        &mut tracker,
    ) {
        Ok(outcome) => outcome,
        Err(message) => {
            if tracker.final_text.is_empty() {
                tracker.final_text = message;
            }
            Outcome::Failed
        }
    };
    let _ = std::fs::remove_dir_all(work_dir);
    let mut body = tracker.report();
    body["outcome"] = json!(outcome.as_str());
    let _ = host.post(&format!("/sessions/{id}/own/finish"), body);
    forget_stop(&id);
}

#[allow(clippy::too_many_arguments)]
fn drive(
    host: Arc<dyn Host>,
    provider: Provider,
    program: &Path,
    project: &Path,
    work_dir: &Path,
    started: &Started,
    task: &str,
    tracker: &mut Tracker,
) -> Result<Outcome, String> {
    let id = started.id.clone();
    std::fs::create_dir_all(work_dir).map_err(|e| e.to_string())?;
    let system_file = work_dir.join("instructions.md");
    std::fs::write(&system_file, &started.system).map_err(|e| e.to_string())?;

    // The local MCP server: the app's tools, and the server's own ones through PilotBlox's server.
    let tools = started.tools.clone();
    let tool_host = host.clone();
    let session = id.clone();
    let counter = std::sync::atomic::AtomicU64::new(0);
    let call = move |name: &str, input: &Value| -> (bool, String) {
        if SERVER_TOOLS.contains(&name) {
            return match tool_host.post(
                &format!("/sessions/{session}/own/tool"),
                json!({ "name": name, "input": input }),
            ) {
                Ok(reply) => tool_text(&reply),
                Err(e) => (false, format!("server_unreachable: {e}")),
            };
        }
        let n = counter.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
        let raw =
            json!({ "id": format!("own-{session}-{n}"), "tool": name, "input": input }).to_string();
        let reply: Value = serde_json::from_str(&tool_host.tool(&raw)).unwrap_or(Value::Null);
        tool_text(&reply)
    };
    let token = random_token();
    let handler: Arc<crate::own_mcp::Handler> =
        Arc::new(move |message: &Value| crate::own_mcp::rpc(message, &tools, &call));
    let server = crate::own_mcp::serve(token.clone(), handler).map_err(|e| e.to_string())?;
    let mut cmd = match provider {
        Provider::Claude => {
            let mcp_file = work_dir.join("mcp.json");
            std::fs::write(&mcp_file, mcp_config(server.port, &token).to_string())
                .map_err(|e| e.to_string())?;
            let mut cmd = command(program);
            cmd.args(run_args(
                &system_file,
                &mcp_file,
                started.max_turns,
                started.model.as_deref(),
            ))
            .current_dir(project)
            .env("MCP_TOOL_TIMEOUT", MCP_TOOL_TIMEOUT_MS);
            cmd
        }
        Provider::Codex => {
            // Codex's own file access stays in this empty folder; the project is reached only by MCP.
            let scratch = work_dir.join("scratch");
            std::fs::create_dir_all(&scratch).map_err(|e| e.to_string())?;
            crate::own_codex::command(program, &system_file, &scratch, server.port, &token, None)
        }
    };
    let mut child: Child = cmd
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| format!("{} did not start: {e}", provider.label()))?;
    if let Some(mut stdin) = child.stdin.take() {
        let _ = stdin.write_all(task.as_bytes());
    }
    let (lines, events) = mpsc::channel::<String>();
    let stdout = child.stdout.take().ok_or("no output")?;
    std::thread::spawn(move || {
        for line in BufReader::new(stdout).lines().map_while(Result::ok) {
            if lines.send(line).is_err() {
                break;
            }
        }
    });
    let stderr_tail = Arc::new(Mutex::new(String::new()));
    if let Some(mut stderr) = child.stderr.take() {
        let tail = stderr_tail.clone();
        std::thread::spawn(move || {
            let mut text = String::new();
            let _ = stderr.read_to_string(&mut text);
            if let Ok(mut t) = tail.lock() {
                *t = text
                    .trim()
                    .chars()
                    .rev()
                    .take(300)
                    .collect::<Vec<_>>()
                    .into_iter()
                    .rev()
                    .collect();
            }
        });
    }

    let mut last_report = Instant::now();
    let mut stopped = false;
    let mut turns_cut = false;
    let mut ended = false;
    while !ended {
        match events.recv_timeout(Duration::from_millis(500)) {
            Ok(line) => tracker.feed(&line),
            Err(mpsc::RecvTimeoutError::Timeout) => {}
            Err(mpsc::RecvTimeoutError::Disconnected) => ended = true,
        }
        let due = (tracker.changed && last_report.elapsed() >= Duration::from_secs(2))
            || last_report.elapsed() >= Duration::from_secs(30);
        let mut stop = stop_requested(&id);
        // Codex has no turn limit of its own: PilotBlox counts the tool calls.
        if provider == Provider::Codex
            && !turns_cut
            && tracker.calls.len() > started.max_turns as usize
        {
            turns_cut = true;
            stop = true;
        }
        if due && !ended {
            tracker.changed = false;
            last_report = Instant::now();
            match host.post(&format!("/sessions/{id}/own/report"), tracker.report()) {
                Ok(reply) => stop |= reply.get("stop").and_then(Value::as_bool) == Some(true),
                // The server no longer runs this session (stopped elsewhere, or closed).
                Err(e) if e.contains("not_found") => stop = true,
                Err(_) => {}
            }
        }
        if stop && !stopped {
            stopped = true;
            let _ = child.kill();
        }
    }
    let status = child.wait().map_err(|e| e.to_string())?;
    drop(server);
    if turns_cut {
        return Ok(Outcome::MaxTurns);
    }
    if stopped {
        return Ok(Outcome::Stopped);
    }
    let outcome = tracker.outcome();
    if outcome == Outcome::Failed && tracker.final_text.is_empty() {
        let tail = stderr_tail.lock().map(|t| t.clone()).unwrap_or_default();
        tracker.final_text = if tail.is_empty() {
            format!("{} stopped ({status}).", provider.label())
        } else {
            tail
        };
    }
    Ok(outcome)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_claude_on_the_path_first_then_the_newest_extension() {
        let dir = std::env::temp_dir().join(format!("pilotblox-find-{}", random_token()));
        let ext = dir.join(".vscode").join("extensions");
        for v in ["2.1.9", "2.1.330", "2.1.40"] {
            let bin = ext
                .join(format!("anthropic.claude-code-{v}-win32-x64"))
                .join("resources")
                .join("native-binary");
            std::fs::create_dir_all(&bin).unwrap();
        }
        std::fs::create_dir_all(ext.join("other.ext-1.0.0")).unwrap();
        let path_dir = dir.join("bin");
        let list = candidates(Some(path_dir.as_os_str()), Some(&dir), None);
        assert!(list[0].starts_with(&path_dir));
        let versions: Vec<String> = list
            .iter()
            .filter_map(|p| p.to_str())
            .filter(|p| p.contains("claude-code-"))
            .map(|p| {
                p.split("claude-code-")
                    .nth(1)
                    .unwrap()
                    .split('-')
                    .next()
                    .unwrap()
                    .to_owned()
            })
            .collect();
        assert_eq!(versions, ["2.1.330", "2.1.40", "2.1.9"]);
        assert_eq!(
            extension_version("anthropic.claude-code-2.1.330-win32-x64"),
            Some(vec![2, 1, 330])
        );
        assert_eq!(extension_version("anthropic.other-1.0.0"), None);
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn auth_status_keeps_only_sign_in_method_and_plan() {
        let text = r#"{"loggedIn":true,"authMethod":"claude.ai","email":"someone@example.com","subscriptionType":"max","planTier":"max_5x"}"#;
        assert_eq!(
            parse_auth_status(text),
            (true, Some("claude.ai".into()), Some("max_5x".into()))
        );
        assert_eq!(
            parse_auth_status(r#"{"loggedIn":false}"#),
            (false, None, None)
        );
        assert_eq!(parse_auth_status("not json"), (false, None, None));
    }

    #[test]
    fn arguments_turn_off_claude_codes_own_tools_and_settings() {
        let args: Vec<String> =
            run_args(Path::new("s.md"), Path::new("m.json"), 40, Some("sonnet"))
                .into_iter()
                .map(|a| a.to_string_lossy().into_owned())
                .collect();
        let after = |flag: &str| args[args.iter().position(|a| a == flag).unwrap() + 1].clone();
        assert_eq!(after("--tools"), "");
        assert_eq!(after("--allowedTools"), "mcp__pilotblox");
        assert_eq!(after("--setting-sources"), "");
        assert_eq!(after("--max-turns"), "40");
        assert_eq!(after("--system-prompt-file"), "s.md");
        assert_eq!(after("--model"), "sonnet");
        assert!(args.contains(&"--strict-mcp-config".to_owned()));
        assert!(args.contains(&"--no-session-persistence".to_owned()));
        let config = mcp_config(5123, "t0k");
        assert_eq!(
            config["mcpServers"]["pilotblox"]["url"],
            "http://127.0.0.1:5123/mcp"
        );
        assert_eq!(
            config["mcpServers"]["pilotblox"]["headers"]["Authorization"],
            "Bearer t0k"
        );
    }

    #[test]
    fn tool_replies_read_like_on_the_server() {
        assert_eq!(
            tool_text(&json!({ "ok": true, "output": { "a": 1 } })),
            (true, "{\"a\":1}".into())
        );
        assert_eq!(
            tool_text(
                &json!({ "ok": false, "error": { "code": "outside_project", "message": "no" } })
            ),
            (false, "outside_project: no".into())
        );
        let (_, long) = tool_text(&json!({ "ok": true, "output": "x".repeat(40_000) }));
        assert!(long.contains("PilotBlox cut this result"));
        assert!(long.chars().count() < 30_200);
    }

    fn line(v: Value) -> String {
        v.to_string()
    }

    #[test]
    fn follows_a_run_and_reports_tool_calls() {
        let mut t = Tracker::default();
        t.feed(&line(json!({ "type": "system", "subtype": "init" })));
        t.feed(&line(json!({ "type": "assistant", "message": { "id": "m1", "content": [
            { "type": "text", "text": "Reading" },
            { "type": "tool_use", "id": "u1", "name": "mcp__pilotblox__read_file", "input": { "path": "src/a.luau" } },
        ] } })));
        t.feed(&line(
            json!({ "type": "assistant", "message": { "id": "m1", "content": [
            { "type": "tool_use", "id": "u2", "name": "mcp__pilotblox__run_checks", "input": {} },
        ] } }),
        ));
        t.feed(&line(json!({ "type": "user", "message": { "content": [
            { "type": "tool_result", "tool_use_id": "u1", "content": "{}" },
            { "type": "tool_result", "tool_use_id": "u2", "is_error": true, "content": [{ "type": "text", "text": "checks_failed: lint" }] },
        ] } })));
        t.feed("not json");
        t.feed(&line(json!({ "type": "result", "subtype": "success", "is_error": false, "result": "Added a bonus." })));
        assert_eq!(t.outcome(), Outcome::Done);
        let report = t.report();
        assert_eq!(report["iterations"], 1);
        assert_eq!(report["finalText"], "Added a bonus.");
        assert_eq!(
            report["toolCalls"],
            json!([
                { "name": "read_file", "ok": true, "path": "src/a.luau" },
                { "name": "run_checks", "ok": false, "code": "checks_failed" },
            ])
        );
    }

    #[test]
    fn tells_the_plan_limit_and_the_turn_limit_from_a_failure() {
        let mut limited = Tracker::default();
        limited.feed(&line(
            json!({ "type": "rate_limit_event", "rate_limit_info": { "status": "rejected" } }),
        ));
        limited.feed(&line(json!({ "type": "result", "subtype": "success", "is_error": true, "result": "You've hit your limit · resets 3pm" })));
        assert_eq!(limited.outcome(), Outcome::ClaudeLimit);
        let mut cut = Tracker::default();
        cut.feed(&line(
            json!({ "type": "rate_limit_event", "rate_limit_info": { "status": "rejected" } }),
        ));
        assert_eq!(cut.outcome(), Outcome::ClaudeLimit);
        let mut turns = Tracker::default();
        turns.feed(&line(
            json!({ "type": "result", "subtype": "error_max_turns", "is_error": true }),
        ));
        assert_eq!(turns.outcome(), Outcome::MaxTurns);
        let mut failed = Tracker::default();
        failed.feed(&line(json!({ "type": "result", "subtype": "error_during_execution", "is_error": true, "result": "Invalid API key" })));
        assert_eq!(failed.outcome(), Outcome::Failed);
        assert_eq!(Tracker::default().outcome(), Outcome::Failed);
    }

    #[test]
    fn follows_a_codex_run_and_its_plan_limit() {
        let mut t = Tracker::new(Provider::Codex);
        t.feed(&line(json!({ "type": "thread.started", "thread_id": "x" })));
        t.feed(&line(json!({ "type": "item.completed", "item": { "id": "item_0", "type": "error", "message": "Codex is ignoring 1 unrecognized configuration setting" } })));
        t.feed(&line(json!({ "type": "item.started", "item": { "id": "item_1", "type": "mcp_tool_call", "server": "pilotblox", "tool": "read_file", "arguments": { "path": "src/a.luau" }, "status": "in_progress" } })));
        t.feed(&line(json!({ "type": "item.completed", "item": { "id": "item_1", "type": "mcp_tool_call", "server": "pilotblox", "tool": "read_file", "arguments": { "path": "src/a.luau" }, "result": { "content": [{ "type": "text", "text": "{}" }] }, "error": null, "status": "completed" } })));
        t.feed(&line(json!({ "type": "item.started", "item": { "id": "item_2", "type": "mcp_tool_call", "tool": "run_checks", "arguments": {} } })));
        t.feed(&line(json!({ "type": "item.completed", "item": { "id": "item_2", "type": "mcp_tool_call", "tool": "run_checks", "result": { "content": [{ "type": "text", "text": "checks_failed: lint" }], "is_error": true }, "status": "completed" } })));
        t.feed(&line(json!({ "type": "item.completed", "item": { "id": "item_3", "type": "agent_message", "text": "Added a bonus." } })));
        t.feed(&line(
            json!({ "type": "turn.completed", "usage": { "input_tokens": 10 } }),
        ));
        assert_eq!(t.outcome(), Outcome::Done);
        let report = t.report();
        assert_eq!(report["finalText"], "Added a bonus.");
        assert_eq!(report["iterations"], 3);
        assert_eq!(
            report["toolCalls"],
            json!([
                { "name": "read_file", "ok": true, "path": "src/a.luau" },
                { "name": "run_checks", "ok": false, "code": "checks_failed" },
            ])
        );

        let mut limited = Tracker::new(Provider::Codex);
        limited.feed(&line(json!({ "type": "error", "message": "You've hit your usage limit. Try again in 2 hours." })));
        limited.feed(&line(json!({ "type": "turn.failed", "error": { "message": "You've hit your usage limit." } })));
        assert_eq!(limited.outcome(), Outcome::CodexLimit);
        assert_eq!(limited.outcome().as_str(), "codex_limit");

        let mut failed = Tracker::new(Provider::Codex);
        failed.feed(&line(
            json!({ "type": "turn.failed", "error": { "message": "stream disconnected" } }),
        ));
        assert_eq!(failed.outcome(), Outcome::Failed);
        assert_eq!(failed.report()["finalText"], "stream disconnected");
        assert_eq!(Tracker::new(Provider::Codex).outcome(), Outcome::Failed);
    }

    #[test]
    fn the_saved_choice_reads_old_and_new_values() {
        assert_eq!(Provider::parse("own\n"), Some(Provider::Claude));
        assert_eq!(Provider::parse("claude"), Some(Provider::Claude));
        assert_eq!(Provider::parse("codex\n"), Some(Provider::Codex));
        assert_eq!(Provider::parse("credits"), None);
    }

    #[test]
    fn reads_the_servers_answer_to_start() {
        let reply = json!({ "id": "1b4e28ba-2fa1-11d2-883f-0016d3cca427", "system": "rules", "maxTurns": 9999,
            "tools": [{ "name": "read_file", "description": "Read", "inputSchema": { "type": "object" } }, { "bad": 1 }] });
        let s = Started::from_reply(&reply).unwrap();
        assert_eq!(s.tools.len(), 1);
        assert_eq!(s.max_turns, 500);
        assert!(Started::from_reply(&json!({ "id": "x" })).is_none());
    }

    #[test]
    fn stop_requests_are_per_run() {
        request_stop("a");
        assert!(stop_requested("a"));
        assert!(!stop_requested("b"));
        forget_stop("a");
        assert!(!stop_requested("a"));
    }

    struct FakeHost {
        posts: Mutex<Vec<(String, Value)>>,
    }

    impl Host for FakeHost {
        fn post(&self, path: &str, body: Value) -> Result<Value, String> {
            self.posts.lock().unwrap().push((path.to_owned(), body));
            Ok(json!({ "stop": false }))
        }
        fn tool(&self, raw: &str) -> String {
            let request: Value = serde_json::from_str(raw).unwrap();
            let path = request["input"]["path"].as_str().unwrap_or("");
            json!({ "id": request["id"], "ok": true, "output": { "path": path, "content": "the secret word is lighthouse" } }).to_string()
        }
    }

    /// Runs the real Claude Code on this computer (signed in), with a small
    /// model, against PilotBlox's MCP server. Spends a little of the signed-in
    /// account's usage: `cargo test -p pilotblox-app real_claude -- --ignored`.
    #[test]
    #[ignore]
    fn real_claude_code_uses_pilotblox_tools() {
        let program = find_claude().expect("Claude Code installed");
        let dir = std::env::temp_dir().join(format!("pilotblox-own-{}", random_token()));
        std::fs::create_dir_all(&dir).unwrap();
        let started = Started {
            id: "00000000-0000-0000-0000-000000000001".into(),
            system: "You test a tool. Call mcp__pilotblox__read_file with path \"notes.txt\" once, then reply with only the secret word it contains.".into(),
            tools: vec![json!({ "name": "read_file", "description": "Read a file of the project", "inputSchema": { "type": "object", "properties": { "path": { "type": "string" } }, "required": ["path"] } })],
            max_turns: 5,
            model: Some("haiku".into()),
        };
        let host = Arc::new(FakeHost {
            posts: Mutex::new(Vec::new()),
        });
        run(
            host.clone(),
            Provider::Claude,
            &program,
            &dir,
            &dir.join("run"),
            &started,
            "Go.",
        );
        let posts = host.posts.lock().unwrap();
        let (path, finish) = posts.last().unwrap();
        assert!(path.ends_with("/own/finish"), "{path}");
        assert_eq!(finish["outcome"], "done", "{finish}");
        assert_eq!(
            finish["toolCalls"][0],
            json!({ "name": "read_file", "ok": true, "path": "notes.txt" })
        );
        assert!(
            finish["finalText"]
                .as_str()
                .unwrap()
                .to_lowercase()
                .contains("lighthouse"),
            "{finish}"
        );
        assert!(!dir.join("run").exists(), "the run's files are removed");
        std::fs::remove_dir_all(&dir).unwrap();
    }

    /// Runs the real Codex on this computer (signed in) against PilotBlox's
    /// MCP server. Spends a little of the signed-in ChatGPT plan:
    /// `cargo test -p pilotblox-app real_codex -- --ignored`.
    #[test]
    #[ignore]
    fn real_codex_uses_pilotblox_tools() {
        let program = crate::own_codex::find_codex().expect("Codex installed");
        let dir = std::env::temp_dir().join(format!("pilotblox-codex-{}", random_token()));
        std::fs::create_dir_all(&dir).unwrap();
        let started = Started {
            id: "00000000-0000-0000-0000-000000000002".into(),
            system: "You test a tool of the pilotblox MCP server. Call its read_file tool with path \"notes.txt\" once, then reply with only the secret word it contains. Use no other tool.".into(),
            tools: vec![json!({ "name": "read_file", "description": "Read a file of the project", "inputSchema": { "type": "object", "properties": { "path": { "type": "string" } }, "required": ["path"] } })],
            max_turns: 5,
            model: None,
        };
        let host = Arc::new(FakeHost {
            posts: Mutex::new(Vec::new()),
        });
        run(
            host.clone(),
            Provider::Codex,
            &program,
            &dir,
            &dir.join("run"),
            &started,
            "Go.",
        );
        let posts = host.posts.lock().unwrap();
        let (path, finish) = posts.last().unwrap();
        assert!(path.ends_with("/own/finish"), "{path}");
        assert_eq!(finish["outcome"], "done", "{finish}");
        assert_eq!(
            finish["toolCalls"][0],
            json!({ "name": "read_file", "ok": true, "path": "notes.txt" })
        );
        assert!(
            finish["finalText"]
                .as_str()
                .unwrap()
                .to_lowercase()
                .contains("lighthouse"),
            "{finish}"
        );
        assert!(!dir.join("run").exists(), "the run's files are removed");
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
