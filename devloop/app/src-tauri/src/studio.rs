//! Bridge to the creator's open Roblox Studio (F5.8, Windows only): the app
//! starts Roblox's own `StudioMCP.exe` and speaks MCP (JSON-RPC over stdio)
//! with it, so the agent can see the Studio state, start and stop a play test
//! and read the output. The agent gets nothing else: no running Luau, no
//! editing the place. The automatic clip session ([`crate::showcase`]) also
//! runs the game's showcase driver in the play test, records the viewport
//! with Studio's own capture and presses keys, through [`tool`].

use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::mpsc;
use std::time::Duration;

use serde_json::{Value, json};

/// Console programs run without a window: from the app (a GUI process) each
/// one would otherwise flash a console on Windows.
pub fn no_window(command: &mut Command) -> &mut Command {
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        const CREATE_NO_WINDOW: u32 = 0x0800_0000;
        command.creation_flags(CREATE_NO_WINDOW);
    }
    command
}

/// Output kept for the agent (the end of Studio's console).
const MAX_OUTPUT_CHARS: usize = 20_000;
const CALL_TIMEOUT: Duration = Duration::from_secs(60);

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct StudioError {
    pub code: &'static str,
    pub message: String,
}

impl StudioError {
    fn new(code: &'static str, message: impl ToString) -> Self {
        Self {
            code,
            message: message.to_string(),
        }
    }
}

fn request(id: u64, method: &str, params: Value) -> String {
    json!({ "jsonrpc": "2.0", "id": id, "method": method, "params": params }).to_string()
}

/// Reads lines until the answer to `id` (notifications and other messages are skipped).
fn answer<R: BufRead>(reader: &mut R, id: u64) -> Result<Value, StudioError> {
    let mut line = String::new();
    loop {
        line.clear();
        let read = reader
            .read_line(&mut line)
            .map_err(|e| StudioError::new("studio_failed", e))?;
        if read == 0 {
            return Err(StudioError::new(
                "studio_failed",
                "Studio's MCP server closed",
            ));
        }
        let Ok(message) = serde_json::from_str::<Value>(line.trim()) else {
            continue;
        };
        if message.get("id").and_then(Value::as_u64) != Some(id) {
            continue;
        }
        if let Some(error) = message.get("error") {
            let text = error
                .get("message")
                .and_then(Value::as_str)
                .unwrap_or("error");
            return Err(StudioError::new("studio_failed", text));
        }
        return Ok(message.get("result").cloned().unwrap_or(Value::Null));
    }
}

/// The text of a tool result (`content[].text` joined).
pub fn result_text(result: &Value) -> String {
    result
        .get("content")
        .and_then(Value::as_array)
        .map(|items| {
            items
                .iter()
                .filter_map(|item| item.get("text").and_then(Value::as_str))
                .collect::<Vec<_>>()
                .join("\n")
        })
        .unwrap_or_default()
}

/// One MCP session: initialize, then one `tools/call`. Generic over the
/// streams so the protocol is tested without Studio.
pub fn call_tool<R: BufRead, W: Write>(
    reader: &mut R,
    writer: &mut W,
    tool: &str,
    arguments: Value,
) -> Result<Value, StudioError> {
    let io = |e: std::io::Error| StudioError::new("studio_failed", e);
    let init = request(
        1,
        "initialize",
        json!({
            "protocolVersion": "2025-06-18",
            "capabilities": {},
            "clientInfo": { "name": "pilotblox", "version": env!("CARGO_PKG_VERSION") }
        }),
    );
    writeln!(writer, "{init}").map_err(io)?;
    writer.flush().map_err(io)?;
    answer(reader, 1)?;
    writeln!(
        writer,
        "{}",
        json!({ "jsonrpc": "2.0", "method": "notifications/initialized" })
    )
    .map_err(io)?;
    // Each call starts its own StudioMCP, and Studio's plugin takes a moment
    // to reach it: until then every tool answers that no Studio is connected.
    // The same call is asked again for a few seconds before giving up.
    let mut id = 2;
    let mut waited = Duration::ZERO;
    loop {
        writeln!(
            writer,
            "{}",
            request(
                id,
                "tools/call",
                json!({ "name": tool, "arguments": arguments })
            )
        )
        .map_err(io)?;
        writer.flush().map_err(io)?;
        let result = answer(reader, id)?;
        let text = result_text(&result);
        if not_connected(&text) && waited < CONNECT_GRACE {
            std::thread::sleep(CONNECT_RETRY);
            waited += CONNECT_RETRY;
            id += 1;
            continue;
        }
        if result.get("isError").and_then(Value::as_bool) == Some(true) || not_connected(&text) {
            let code = if not_connected(&text) {
                "studio_not_connected"
            } else {
                "studio_failed"
            };
            return Err(StudioError::new(code, text));
        }
        return Ok(result);
    }
}

/// How long a call waits for Studio's plugin to connect to its StudioMCP.
const CONNECT_GRACE: Duration = Duration::from_secs(12);
const CONNECT_RETRY: Duration = Duration::from_millis(1500);

/// StudioMCP's answer while no Studio window is connected to it.
fn not_connected(text: &str) -> bool {
    text.to_ascii_lowercase()
        .contains("no roblox studio instances are connected")
}

/// Roblox's `StudioMCP.exe`: the newest one under `%LOCALAPPDATA%\Roblox\Versions`.
fn studio_mcp() -> Result<PathBuf, StudioError> {
    if !cfg!(windows) {
        return Err(StudioError::new(
            "studio_unavailable",
            "Roblox Studio only runs on Windows; use the cloud test instead",
        ));
    }
    let base = std::env::var_os("LOCALAPPDATA")
        .map(PathBuf::from)
        .ok_or_else(|| StudioError::new("studio_unavailable", "LOCALAPPDATA is not set"))?
        .join("Roblox")
        .join("Versions");
    let newest = std::fs::read_dir(&base)
        .map_err(|_| StudioError::new("studio_unavailable", "Roblox Studio is not installed"))?
        .flatten()
        .map(|entry| entry.path().join("StudioMCP.exe"))
        .filter(|exe| exe.is_file())
        .max_by_key(|exe| exe.metadata().and_then(|m| m.modified()).ok());
    newest.ok_or_else(|| {
        StudioError::new(
            "studio_unavailable",
            "Roblox Studio's MCP server was not found; update Roblox Studio",
        )
    })
}

/// Studio's own program file name.
const STUDIO_EXE: &str = "RobloxStudioBeta.exe";

/// Where Roblox installs Studio: for this user first, then for all users.
fn install_roots() -> Vec<PathBuf> {
    let mut roots = Vec::new();
    if let Some(local) = std::env::var_os("LOCALAPPDATA") {
        roots.push(PathBuf::from(local).join("Roblox").join("Versions"));
    }
    for var in ["ProgramFiles(x86)", "ProgramFiles"] {
        if let Some(dir) = std::env::var_os(var) {
            roots.push(PathBuf::from(dir).join("Roblox").join("Versions"));
        }
    }
    roots
}

/// The newest Studio among the version folders of these roots.
pub fn newest_studio(roots: &[PathBuf]) -> Option<PathBuf> {
    roots
        .iter()
        .filter_map(|root| std::fs::read_dir(root).ok())
        .flat_map(|entries| entries.flatten())
        .map(|entry| entry.path().join(STUDIO_EXE))
        .filter(|exe| exe.is_file())
        .max_by_key(|exe| exe.metadata().and_then(|m| m.modified()).ok())
}

/// A path the creator picked counts only if it is Studio's own program.
pub fn is_studio_exe(path: &Path) -> bool {
    path.is_file()
        && path
            .file_name()
            .and_then(|n| n.to_str())
            .is_some_and(|n| n.eq_ignore_ascii_case(STUDIO_EXE))
}

/// Studio on this computer: the path the creator set, else the default install.
pub fn find_studio(custom: Option<&Path>) -> Option<PathBuf> {
    if let Some(path) = custom.filter(|p| is_studio_exe(p)) {
        return Some(path.to_path_buf());
    }
    if !cfg!(windows) {
        return None;
    }
    newest_studio(&install_roots())
}

/// Studio's command line to open one place of one experience for editing.
pub fn edit_place_args(universe_id: u64, place_id: u64) -> Vec<String> {
    vec![
        "-task".into(),
        "EditPlace".into(),
        "-placeId".into(),
        place_id.to_string(),
        "-universeId".into(),
        universe_id.to_string(),
    ]
}

/// Opens the game's place in Studio (a new window; Studio signs in on its own).
/// While it loads, the "Auto Recovery File Found" prompt is answered for the
/// creator (see [`dismiss_recovery_prompt`]).
pub fn open_place(exe: &Path, universe_id: u64, place_id: u64) -> Result<(), StudioError> {
    Command::new(exe)
        .args(edit_place_args(universe_id, place_id))
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .map(|_| ())
        .map_err(|e| StudioError::new("studio_not_found", e))?;
    watch_recovery_prompt();
    Ok(())
}

/// Finds Studio's "Auto Recovery File Found" prompt and presses Ignore, through
/// Windows UI Automation (a small PowerShell script; no window). Only small
/// Studio windows are searched, never the main one. Prints "dismissed" or "none".
const DISMISS_RECOVERY: &str = r#"
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$A = [System.Windows.Automation.AutomationElement]
$scope = [System.Windows.Automation.TreeScope]
$done = $false
foreach ($p in Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue) {
  $cond = New-Object System.Windows.Automation.PropertyCondition($A::ProcessIdProperty, $p.Id)
  foreach ($w in $A::RootElement.FindAll($scope::Children, $cond)) {
    if ($w.Current.Name -match ' - Roblox Studio$' -or $w.Current.ClassName -eq 'RBX::Studio::MainWindow') { continue }
    $all = $w.FindAll($scope::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
    $recovery = $false; $ignore = $null
    foreach ($e in $all) {
      $n = $e.Current.Name
      if ($n -match 'Recovery File|recovery file|recupera') { $recovery = $true }
      if ($e.Current.ControlType -eq [System.Windows.Automation.ControlType]::Button -and $n -match '^(Ignore|Ignorar)$') { $ignore = $e }
    }
    if ($recovery -and $ignore) {
      $ignore.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
      $done = $true
    }
  }
}
if ($done) { 'dismissed' } else { 'none' }
"#;

/// Brings a Studio window to the front: Studio renders a play test at full
/// speed only while focused (behind other windows it drops to about 10 fps).
/// The window is found by the name Studio's MCP lists for it; best effort.
const FOCUS_STUDIO: &str = r#"
$name = $env:PILOTBLOX_STUDIO_NAME
$shell = New-Object -ComObject WScript.Shell
foreach ($p in Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue) {
  if ($p.MainWindowTitle -and $p.MainWindowTitle.Contains($name)) { [void]$shell.AppActivate($p.Id); break }
}
"#;

/// The part of a Studio window's title that names its place: the name without
/// the file extension or the " (placeId: …)" the MCP list adds.
pub fn window_name(name: &str) -> String {
    let name = name.split(" (placeId:").next().unwrap_or(name);
    name.trim_end_matches(".rbxlx")
        .trim_end_matches(".rbxl")
        .to_owned()
}

pub fn bring_to_front(studio_id: &str) {
    if !cfg!(windows) {
        return;
    }
    let Ok(listed) = run("list_roblox_studios", json!({})) else {
        return;
    };
    let list: Value = serde_json::from_str(&result_text(&listed)).unwrap_or(Value::Null);
    let Some(name) = list
        .get("studios")
        .and_then(Value::as_array)
        .and_then(|all| {
            all.iter()
                .find(|s| s.get("id").and_then(Value::as_str) == Some(studio_id))
        })
        .and_then(|s| {
            // A place opened from a file may have no name, only the file.
            ["name", "file"].iter().find_map(|key| {
                s.get(*key)
                    .and_then(Value::as_str)
                    .filter(|v| !v.is_empty())
            })
        })
    else {
        return;
    };
    let name = window_name(name);
    let mut command = Command::new("powershell");
    let _ = no_window(&mut command)
        .args([
            "-NoProfile",
            "-NonInteractive",
            "-ExecutionPolicy",
            "Bypass",
            "-EncodedCommand",
        ])
        .arg(encoded_script(FOCUS_STUDIO))
        .env("PILOTBLOX_STUDIO_NAME", name)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
}

/// The script as PowerShell's -EncodedCommand wants it (UTF-16LE, base64).
fn encoded_script(script: &str) -> String {
    use base64::Engine as _;
    let bytes: Vec<u8> = script.encode_utf16().flat_map(u16::to_le_bytes).collect();
    base64::engine::general_purpose::STANDARD.encode(bytes)
}

/// Studio shows "Auto Recovery File Found" when it was closed with unsaved
/// changes (the scripts PilotBlox copies in before a test count as changes),
/// and nothing loads until someone answers. The scripts always come from the
/// project on disk, so the prompt is answered with Ignore. True when one was found.
pub fn dismiss_recovery_prompt() -> bool {
    if !cfg!(windows) {
        return false;
    }
    let mut command = Command::new("powershell");
    no_window(&mut command)
        .args([
            "-NoProfile",
            "-NonInteractive",
            "-ExecutionPolicy",
            "Bypass",
            "-EncodedCommand",
        ])
        .arg(encoded_script(DISMISS_RECOVERY))
        .stdin(Stdio::null())
        .stderr(Stdio::null());
    command
        .output()
        .is_ok_and(|out| String::from_utf8_lossy(&out.stdout).contains("dismissed"))
}

/// Looks for the recovery prompt every few seconds for two minutes after Studio starts.
fn watch_recovery_prompt() {
    std::thread::spawn(|| {
        for _ in 0..40 {
            std::thread::sleep(Duration::from_secs(3));
            if dismiss_recovery_prompt() {
                return;
            }
        }
    });
}

/// Opens Studio on its start screen (to create and publish a new experience).
pub fn open_studio(exe: &Path) -> Result<(), StudioError> {
    Command::new(exe)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .map(|_| ())
        .map_err(|e| StudioError::new("studio_not_found", e))
}

/// One `StudioMCP.exe` the app keeps running. Studio's plugin stays connected
/// to it, and the short-lived ones [`run`] starts for each call reach Studio
/// through it. Without it each call starts with no Studio connected and about
/// half of them see no window at all (measured: 4 of 8 listings came back
/// empty; with it, 8 of 8 found the window).
struct Keeper {
    process: std::process::Child,
    // Held so the keeper's stdin stays open: it ends at end of input.
    _stdin: std::process::ChildStdin,
}

static KEEPER: std::sync::Mutex<Option<Keeper>> = std::sync::Mutex::new(None);

/// Starts the keeper when none is running. True when it was just started
/// (Studio's plugin needs a moment to reach it).
fn keep_connected(exe: &Path) -> bool {
    let Ok(mut slot) = KEEPER.lock() else {
        return false;
    };
    if let Some(keeper) = slot.as_mut()
        && keeper
            .process
            .try_wait()
            .is_ok_and(|status| status.is_none())
    {
        return false;
    }
    let Ok(mut process) = no_window(&mut Command::new(exe))
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
    else {
        return false;
    };
    let (Some(mut stdin), Some(stdout)) = (process.stdin.take(), process.stdout.take()) else {
        let _ = process.kill();
        return false;
    };
    let init = request(
        1,
        "initialize",
        json!({
            "protocolVersion": "2025-06-18",
            "capabilities": {},
            "clientInfo": { "name": "pilotblox-keeper", "version": env!("CARGO_PKG_VERSION") }
        }),
    );
    let initialized = json!({ "jsonrpc": "2.0", "method": "notifications/initialized" });
    let _ = writeln!(stdin, "{init}\n{initialized}");
    let _ = stdin.flush();
    // Its output is read and dropped, so a full pipe never blocks it.
    std::thread::spawn(move || {
        let mut sink = BufReader::new(stdout);
        let mut line = String::new();
        while sink.read_line(&mut line).is_ok_and(|read| read > 0) {
            line.clear();
        }
    });
    *slot = Some(Keeper {
        process,
        _stdin: stdin,
    });
    true
}

/// Stops the keeper (when the app closes).
pub fn stop_keeper() {
    if let Ok(mut slot) = KEEPER.lock()
        && let Some(mut keeper) = slot.take()
    {
        let _ = keeper.process.kill();
        let _ = keeper.process.wait();
    }
}

/// Starts Studio's MCP server, runs one tool and stops it.
fn run(tool: &str, arguments: Value) -> Result<Value, StudioError> {
    let exe = studio_mcp()?;
    if keep_connected(&exe) {
        std::thread::sleep(Duration::from_secs(3));
    }
    // Checked every few seconds while Studio opens: never with a window.
    let mut child = no_window(&mut Command::new(exe))
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .map_err(|e| StudioError::new("studio_unavailable", e))?;
    let (Some(mut stdin), Some(stdout)) = (child.stdin.take(), child.stdout.take()) else {
        let _ = child.kill();
        return Err(StudioError::new("studio_failed", "no pipes to Studio"));
    };
    let (sender, receiver) = mpsc::channel();
    let tool = tool.to_owned();
    std::thread::spawn(move || {
        let mut reader = BufReader::new(stdout);
        let _ = sender.send(call_tool(&mut reader, &mut stdin, &tool, arguments));
    });
    let outcome = receiver.recv_timeout(CALL_TIMEOUT).unwrap_or_else(|_| {
        Err(StudioError::new(
            "studio_timeout",
            "Studio did not answer in time",
        ))
    });
    let _ = child.kill();
    let _ = child.wait();
    outcome
}

/// Picks the Studio window of this game: the one whose place id matches, or
/// the only one open when it shows no other game (a local Baseplate, or this
/// game's place unknown). A lone window with another game's place is not it.
pub fn choose_studio(list: &Value, place_id: Option<u64>) -> Option<String> {
    let studios = list.get("studios").and_then(Value::as_array)?;
    let matching = studios.iter().find(|s| {
        place_id.is_some_and(|id| {
            s.get("placeId").and_then(Value::as_u64) == Some(id)
                || s.get("placeId").and_then(Value::as_str) == Some(id.to_string().as_str())
        })
    });
    let other_game = |s: &Value| {
        place_id.is_some()
            && s.get("placeId").is_some_and(|p| {
                p.as_u64().is_some_and(|n| n > 0)
                    || p.as_str().is_some_and(|t| !t.is_empty() && t != "0")
            })
    };
    let chosen = matching.or(match studios.as_slice() {
        [only] if !other_game(only) => Some(only),
        _ => None,
    })?;
    chosen.get("id").and_then(Value::as_str).map(str::to_owned)
}

fn studios(place_id: Option<u64>) -> Result<(Value, Option<String>), StudioError> {
    let list_once = || -> Result<Value, StudioError> {
        let listed = run("list_roblox_studios", json!({}))?;
        Ok(serde_json::from_str(&result_text(&listed)).unwrap_or(Value::Null))
    };
    let mut list = list_once()?;
    // An open Studio can be missing for a moment while its plugin reconnects.
    let empty = |list: &Value| {
        list.get("studios")
            .and_then(Value::as_array)
            .is_none_or(Vec::is_empty)
    };
    if empty(&list) {
        std::thread::sleep(Duration::from_secs(2));
        list = list_once()?;
    }
    let chosen = choose_studio(&list, place_id);
    Ok((list, chosen))
}

/// The Studio window of this game (see [`choose_studio`]), or `studio_not_open`.
pub fn chosen(place_id: Option<u64>) -> Result<String, StudioError> {
    chosen_or_error(place_id)
}

/// Runs one Studio MCP tool on one Studio window and returns its text.
/// Used by the automatic clip session ([`crate::showcase`]), which runs the
/// showcase driver's Luau inside the play test, records it and presses keys.
pub fn tool(studio_id: &str, name: &str, mut arguments: Value) -> Result<String, StudioError> {
    if let Some(map) = arguments.as_object_mut() {
        map.insert("studio_id".into(), json!(studio_id));
    }
    Ok(result_text(&run(name, arguments)?))
}

/// Whether a Studio window has exactly this place open (Roblox refuses to
/// publish a place while it is open in Studio). False when Studio cannot be asked.
pub fn place_open(place_id: u64) -> bool {
    studios(Some(place_id))
        .ok()
        .and_then(|(list, _)| list.get("studios").and_then(Value::as_array).cloned())
        .is_some_and(|studios| studios.iter().any(|s| is_place(s, place_id)))
}

fn is_place(studio: &Value, place_id: u64) -> bool {
    studio.get("placeId").and_then(Value::as_u64) == Some(place_id)
        || studio.get("placeId").and_then(Value::as_str) == Some(place_id.to_string().as_str())
}

fn chosen_or_error(place_id: Option<u64>) -> Result<String, StudioError> {
    studios(place_id)?.1.ok_or_else(|| {
        StudioError::new(
            "studio_not_open",
            "open this game in Roblox Studio (with the PilotBlox project synced) first",
        )
    })
}

/// The agent's `studio_state`: which Studio windows are open and the state of this game's.
pub fn state(place_id: Option<u64>) -> Result<Value, StudioError> {
    let (mut list, mut chosen) = studios(place_id)?;
    // A Studio stuck on the recovery prompt has not loaded the game yet: answer it and look again.
    if chosen.is_none() && dismiss_recovery_prompt() {
        std::thread::sleep(Duration::from_secs(5));
        (list, chosen) = studios(place_id)?;
    }
    let state = match &chosen {
        Some(id) => Some(result_text(&run(
            "get_studio_state",
            json!({ "studio_id": id }),
        )?)),
        None => None,
    };
    Ok(
        json!({ "studios": list.get("studios").cloned().unwrap_or(json!([])), "chosen": chosen, "state": state }),
    )
}

/// Copies the project's scripts into this game's open Studio (see [`crate::studio_sync`]).
pub fn sync_in(id: &str, root: &std::path::Path) -> Result<String, StudioError> {
    let mounts =
        crate::studio_sync::collect(root).map_err(|e| StudioError::new("sync_failed", e))?;
    if mounts.is_empty() {
        return Ok("nothing to copy".to_owned());
    }
    let result = run(
        "execute_luau",
        json!({ "studio_id": id, "datamodel_type": "Edit", "code": crate::studio_sync::apply_code(&mounts) }),
    )?;
    Ok(result_text(&result))
}

/// The agent's `studio_play`: start or stop a play test in this game's Studio.
/// Starting first copies the project's scripts into the place when `root` is
/// given, so the test runs the code on disk.
pub fn play(
    place_id: Option<u64>,
    start: bool,
    root: Option<&std::path::Path>,
) -> Result<Value, StudioError> {
    play_in(&chosen_or_error(place_id)?, start, root)
}

/// [`play`] in one known Studio window.
pub fn play_in(
    id: &str,
    start: bool,
    root: Option<&std::path::Path>,
) -> Result<Value, StudioError> {
    let synced = match (start, root) {
        (true, Some(root)) => Some(sync_in(id, root)?),
        _ => None,
    };
    let result = run(
        "start_stop_play",
        json!({ "studio_id": id, "is_start": start }),
    )?;
    Ok(json!({ "playing": start, "message": result_text(&result), "synced": synced }))
}

/// The agent's `studio_output`: the end of Studio's output log.
pub fn output(place_id: Option<u64>) -> Result<Value, StudioError> {
    let id = chosen_or_error(place_id)?;
    let text = result_text(&run("get_console_output", json!({ "studio_id": id }))?);
    let total = text.chars().count();
    let tail: String = text
        .chars()
        .skip(total.saturating_sub(MAX_OUTPUT_CHARS))
        .collect();
    Ok(json!({ "output": tail, "truncated": total > MAX_OUTPUT_CHARS }))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_studio_window_is_found_by_its_place_name() {
        assert_eq!(window_name("06-bait-buddy.rbxl"), "06-bait-buddy");
        assert_eq!(
            window_name("Duck Blasters (placeId: 126392962728439)"),
            "Duck Blasters"
        );
        assert_eq!(window_name("Plain"), "Plain");
    }

    #[test]
    fn the_recovery_script_is_encoded_for_powershell() {
        use base64::Engine as _;
        let encoded = encoded_script("'x'");
        let bytes = base64::engine::general_purpose::STANDARD
            .decode(encoded)
            .unwrap();
        assert_eq!(bytes, [39, 0, 120, 0, 39, 0]);
        assert!(DISMISS_RECOVERY.contains("Ignore"));
    }
    use std::io::Cursor;

    #[test]
    fn speaks_mcp_initialize_then_one_tool_call() {
        let server = [
            r#"{"jsonrpc":"2.0","method":"notifications/message","params":{}}"#,
            r#"{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":"2025-06-18","capabilities":{}}}"#,
            r#"{"jsonrpc":"2.0","id":2,"result":{"content":[{"type":"text","text":"line one"},{"type":"text","text":"line two"}]}}"#,
        ]
        .join("\n");
        let mut reader = Cursor::new(server.into_bytes());
        let mut sent = Vec::new();
        let result = call_tool(
            &mut reader,
            &mut sent,
            "get_console_output",
            json!({ "studio_id": "s1" }),
        )
        .unwrap();
        assert_eq!(result_text(&result), "line one\nline two");
        let sent = String::from_utf8(sent).unwrap();
        let lines: Vec<Value> = sent
            .lines()
            .map(|l| serde_json::from_str(l).unwrap())
            .collect();
        assert_eq!(lines[0]["method"], "initialize");
        assert_eq!(lines[1]["method"], "notifications/initialized");
        assert_eq!(lines[2]["method"], "tools/call");
        assert_eq!(lines[2]["params"]["name"], "get_console_output");
        assert_eq!(lines[2]["params"]["arguments"]["studio_id"], "s1");
    }

    #[test]
    fn a_call_waits_for_studio_to_connect() {
        let server = [
            r#"{"jsonrpc":"2.0","id":1,"result":{}}"#,
            r#"{"jsonrpc":"2.0","id":2,"result":{"isError":true,"content":[{"type":"text","text":"No Roblox Studio instances are connected. Ask the user"}]}}"#,
            r#"{"jsonrpc":"2.0","id":3,"result":{"content":[{"type":"text","text":"ok"}]}}"#,
        ]
        .join("\n");
        let mut sent = Vec::new();
        let result = call_tool(
            &mut Cursor::new(server.into_bytes()),
            &mut sent,
            "get_studio_state",
            json!({}),
        )
        .unwrap();
        assert_eq!(result_text(&result), "ok");
        let calls = String::from_utf8(sent)
            .unwrap()
            .matches("tools/call")
            .count();
        assert_eq!(calls, 2);
    }

    #[test]
    fn tool_errors_and_closed_servers_are_errors() {
        let failing = [
            r#"{"jsonrpc":"2.0","id":1,"result":{}}"#,
            r#"{"jsonrpc":"2.0","id":2,"result":{"isError":true,"content":[{"type":"text","text":"no studio"}]}}"#,
        ]
        .join("\n");
        let err = call_tool(
            &mut Cursor::new(failing.into_bytes()),
            &mut Vec::new(),
            "x",
            json!({}),
        )
        .unwrap_err();
        assert_eq!(err.message, "no studio");
        let rpc = r#"{"jsonrpc":"2.0","id":1,"error":{"code":-32600,"message":"bad"}}"#;
        assert_eq!(
            call_tool(
                &mut Cursor::new(rpc.as_bytes().to_vec()),
                &mut Vec::new(),
                "x",
                json!({})
            )
            .unwrap_err()
            .message,
            "bad"
        );
        assert_eq!(
            call_tool(
                &mut Cursor::new(Vec::new()),
                &mut Vec::new(),
                "x",
                json!({})
            )
            .unwrap_err()
            .code,
            "studio_failed"
        );
    }

    #[test]
    fn chooses_the_studio_of_this_game() {
        let two = json!({ "studios": [
            { "id": "a", "name": "Other", "placeId": 111 },
            { "id": "b", "name": "Fish Quest", "placeId": "222" }
        ] });
        assert_eq!(choose_studio(&two, Some(222)).as_deref(), Some("b"));
        assert_eq!(choose_studio(&two, Some(111)).as_deref(), Some("a"));
        // Two open and none matches: no guess.
        assert_eq!(choose_studio(&two, Some(999)), None);
        let one = json!({ "studios": [{ "id": "only", "name": "Baseplate" }] });
        assert_eq!(choose_studio(&one, Some(999)).as_deref(), Some("only"));
        // The only window has another game open: it is not this game's.
        let other = json!({ "studios": [{ "id": "wobble", "placeId": 137450221592458u64 }] });
        assert_eq!(choose_studio(&other, Some(999)), None);
        assert_eq!(choose_studio(&other, None).as_deref(), Some("wobble"));
        assert_eq!(choose_studio(&json!({ "studios": [] }), None), None);
    }

    #[test]
    fn finds_the_newest_studio_and_checks_picked_paths() {
        let base = std::env::temp_dir().join(format!("pilotblox-studio-{}", std::process::id()));
        let old = base.join("version-old");
        let new = base.join("version-new");
        let empty = base.join("version-empty");
        for dir in [&old, &new, &empty] {
            std::fs::create_dir_all(dir).unwrap();
        }
        std::fs::write(old.join(STUDIO_EXE), "old").unwrap();
        std::thread::sleep(std::time::Duration::from_millis(30));
        std::fs::write(new.join(STUDIO_EXE), "new").unwrap();
        std::fs::write(empty.join("other.exe"), "x").unwrap();
        assert_eq!(
            newest_studio(std::slice::from_ref(&base)),
            Some(new.join(STUDIO_EXE))
        );
        assert_eq!(newest_studio(&[base.join("missing")]), None);
        // A picked path wins only when it is Studio itself.
        assert!(is_studio_exe(&old.join(STUDIO_EXE)));
        assert!(!is_studio_exe(&empty.join("other.exe")));
        assert!(!is_studio_exe(&base.join("missing").join(STUDIO_EXE)));
        assert_eq!(
            find_studio(Some(&old.join(STUDIO_EXE))),
            Some(old.join(STUDIO_EXE))
        );
        std::fs::remove_dir_all(&base).ok();
    }

    #[test]
    fn tells_a_studio_with_this_place_apart() {
        assert!(is_place(&json!({ "placeId": 222 }), 222));
        assert!(is_place(&json!({ "placeId": "222" }), 222));
        assert!(!is_place(&json!({ "placeId": 111 }), 222));
        assert!(!is_place(&json!({ "name": "Baseplate" }), 222));
    }

    #[test]
    fn opens_the_place_for_editing() {
        assert_eq!(
            edit_place_args(111, 222),
            [
                "-task",
                "EditPlace",
                "-placeId",
                "222",
                "-universeId",
                "111"
            ]
        );
    }

    /// Against Roblox's real `StudioMCP.exe` (Windows with Studio installed):
    /// `cargo test -p pilotblox-app studio_live -- --ignored`.
    #[test]
    #[ignore = "needs Roblox Studio installed"]
    fn studio_live_lists_open_windows() {
        let state = state(None).unwrap();
        assert!(state["studios"].is_array(), "{state}");
        println!("{state}");
    }
}
