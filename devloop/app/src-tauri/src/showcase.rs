//! Automatic TikTok clips (Windows): PilotBlox directs the game's best scenes
//! in Roblox Studio and records them, then hands the takes to the clips
//! service, which edits vertical clips and queues them for the creator to
//! review and publish.
//!
//! One session at a time, on a background thread:
//! 1. find (or open) this game's Studio window, copy the project's scripts in
//!    and start a play test;
//! 2. set Studio's device simulator to a vertical phone (1080x1920) and bring
//!    Studio to the front (it renders at full speed only there);
//! 3. inject the showcase runtimes: a LocalScript with the game's own
//!    `pilotblox/showcase.luau` (written by the agent when it studies the
//!    game, never shipped: Rojo does not map that folder) and a Script with
//!    its `pilotblox/stage.server.luau`, each answering through a
//!    BindableFunction. A game without its own scenes is not recorded: every
//!    scene is planned for its game, there is no generic walker;
//! 4. the driver lists scenes: PilotBlox [`plan`]s which to record, and for
//!    each take prepares the server, starts Studio's capture, runs the
//!    driver's steps (keys, stage cues, camera) until it says "done", stops the
//!    capture, reads the take's [`Metrics`] and resets. A take whose payoff
//!    marker did not fire, whose subject left the screen, whose avatar got
//!    stuck, or that the clips service's critique rejects, is recorded again
//!    (at most [`MAX_RETAKES`] times);
//! 5. the takes go to the clips service (`POST /api/clips/studio`).

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Mutex, OnceLock};
use std::time::{Duration, Instant};

use pilotblox_roblox::SystemStore;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use tauri::{AppHandle, Manager, State};

use crate::backend::Backend;
use crate::showcase_bar::{
    self, Director, Failure, History, Progress, SceneReport, Standing, Tried,
};
use crate::studio::{self, StudioError};

/// The client runtime (a LocalScript) the driver is placed in.
pub const CLIENT_RUNTIME: &str = include_str!("showcase_client.luau");
/// The server runtime (a Script) the stage is placed in.
pub const SERVER_RUNTIME: &str = include_str!("showcase_server.luau");
/// Where a game keeps its own driver (outside the Rojo tree, never published).
pub const OWN_DRIVER: &str = "pilotblox/showcase.luau";
/// Where a game keeps its server stage (scene setup with the game's modules).
pub const OWN_STAGE: &str = "pilotblox/stage.server.luau";
/// The code the scenes were written for: a hash of `src/` (see [`src_hash`]).
pub const STUDY_FILE: &str = "pilotblox/study.json";
/// Most clips one session makes.
pub const MAX_CLIPS: u32 = 12;
/// Takes of one scene beyond the first.
pub const MAX_RETAKES: u32 = 2;
/// Longest take: Roblox stops a capture near 30 s.
const TAKE_LIMIT: f64 = 28.0;
/// How long a driver may take to get into the action before a take.
const WARM_UP: Duration = Duration::from_secs(45);

static APP: OnceLock<AppHandle> = OnceLock::new();

/// Keeps the app's handle for the agent's `showcase_take` tool (it needs the clips service).
pub fn init(handle: &AppHandle) {
    let _ = APP.set(handle.clone());
}

/// What the session needs about the game (see `Backend::showcase_target`).
pub struct Target {
    pub root: PathBuf,
    pub place_id: Option<u64>,
    pub has_ids: bool,
    pub name: String,
    pub description: String,
}

#[derive(Debug, Clone, Default, Serialize, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct Status {
    /// idle, running, done, failed or cancelled.
    pub state: String,
    /// studio, loading, recording, importing (while running).
    pub step: String,
    pub game: Option<String>,
    pub path: Option<PathBuf>,
    pub count: u32,
    pub segment: u32,
    pub segments: u32,
    /// The scene being recorded (version 2 drivers) and its take.
    pub scene: Option<String>,
    pub take: u32,
    pub error: Option<String>,
    /// The recording created in the clips service.
    pub recording: Option<String>,
    /// Scenes that passed the bar so far.
    pub approved: u32,
    /// Every scene tried, with what became of it.
    pub scenes: Vec<SceneReport>,
    /// The agent's fix round of the scene being fixed (step "fixing").
    pub round: u32,
    /// Seconds left, as estimated now.
    pub eta: u32,
    /// Fewer clips than asked for, or a thin driver: why, for the creator.
    pub warning: Option<String>,
}

#[derive(Default)]
pub struct Showcase {
    status: Mutex<Status>,
    cancel: AtomicBool,
}

impl Showcase {
    fn set(&self, change: impl FnOnce(&mut Status)) {
        if let Ok(mut status) = self.status.lock() {
            change(&mut status);
        }
    }

    fn snapshot(&self) -> Status {
        self.status.lock().map(|s| s.clone()).unwrap_or_default()
    }

    fn cancelled(&self) -> bool {
        self.cancel.load(Ordering::SeqCst)
    }
}

/// One scene of a version 2 driver.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Scene {
    pub id: String,
    #[serde(default)]
    pub title: String,
    #[serde(default)]
    pub hook: String,
    #[serde(default = "one")]
    pub weight: f64,
    #[serde(default = "eighteen")]
    pub seconds: f64,
    /// What the camera follows ("the toaster"), in words the critique checks on the picture.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub subject: String,
    /// What the hook promises the viewer will see ("the bath water turns red").
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub promise: String,
}

fn one() -> f64 {
    1.0
}

fn eighteen() -> f64 {
    18.0
}

/// What the driver says about itself (the client runtime's `meta` answer).
#[derive(Debug, Clone, PartialEq, Deserialize)]
pub struct Meta {
    #[serde(default = "version_one")]
    pub version: u32,
    #[serde(default)]
    pub scenes: Vec<Scene>,
}

fn version_one() -> u32 {
    1
}

/// Reads the `meta` answer; a driver error comes back as its message.
pub fn parse_meta(text: &str) -> Result<Meta, String> {
    let text = text.trim();
    if let Some(error) = text.strip_prefix("error:") {
        return Err(error.trim().to_owned());
    }
    let mut meta: Meta =
        serde_json::from_str(text).map_err(|e| format!("bad showcase meta: {e}"))?;
    meta.scenes.retain(|s| {
        !s.id.is_empty()
            && s.id.len() <= 40
            && s.id
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-')
    });
    for scene in &mut meta.scenes {
        scene.weight = if scene.weight.is_finite() {
            scene.weight.clamp(0.1, 10.0)
        } else {
            1.0
        };
        scene.seconds = if scene.seconds.is_finite() {
            scene.seconds.clamp(6.0, 24.0)
        } else {
            18.0
        };
        scene.title = scene.title.chars().take(80).collect();
        scene.hook = scene.hook.chars().take(64).collect();
        scene.subject = scene.subject.chars().take(120).collect();
        scene.promise = scene.promise.chars().take(160).collect();
    }
    Ok(meta)
}

/// A Luau long string holding `text` exactly (a level the text cannot close).
pub fn long_string(text: &str) -> String {
    let mut level = 1;
    while text.contains(&format!("]{}]", "=".repeat(level))) {
        level += 1;
    }
    let eq = "=".repeat(level);
    format!("[{eq}[\n{text}]{eq}]")
}

/// The client runtime with the driver in place.
pub fn client_source(driver: &str) -> String {
    CLIENT_RUNTIME.replacen("--PILOTBLOX_DRIVER--", driver, 1)
}

/// The server runtime with the stage in place.
pub fn server_source(stage: &str) -> String {
    SERVER_RUNTIME.replacen("--PILOTBLOX_STAGE--", stage, 1)
}

/// Luau that puts a runtime script (with its Bridge) under `parent` and waits for it to answer.
pub fn inject_code(parent: &str, class: &str, source: &str) -> String {
    format!(
        "local parent = {parent}\n\
local old = parent:FindFirstChild(\"PilotBloxShowcase\")\n\
if old then old:Destroy() end\n\
local script = Instance.new(\"{class}\")\n\
script.Name = \"PilotBloxShowcase\"\n\
local bridge = Instance.new(\"BindableFunction\")\n\
bridge.Name = \"Bridge\"\n\
bridge.Parent = script\n\
script.Source = {}\n\
script.Parent = parent\n\
local answer = \"\"\n\
local deadline = os.clock() + 20\n\
while os.clock() < deadline do\n\
\tlocal result = nil\n\
\ttask.spawn(function()\n\
\t\tlocal ok, value = pcall(function() return bridge:Invoke(\"ping\") end)\n\
\t\tresult = if ok then tostring(value) else \"error: \" .. tostring(value)\n\
\tend)\n\
\tlocal asked = os.clock()\n\
\twhile result == nil and os.clock() - asked < 2 do task.wait(0.1) end\n\
\tif result == \"ok\" then return \"ready\" end\n\
\tif result and string.sub(result, 1, 6) == \"error:\" then return result end\n\
\tanswer = result or answer\n\
\ttask.wait(0.2)\n\
end\n\
if answer == \"loading\" then return \"error: the showcase script was still loading after 20 seconds (it waits on something the game never creates)\" end\n\
return \"error: the showcase runtime did not start (a syntax error in the script? see Studio's output)\"",
        long_string(source)
    )
}

const CLIENT_PARENT: &str =
    "game:GetService(\"Players\").LocalPlayer:WaitForChild(\"PlayerScripts\")";
const SERVER_PARENT: &str = "game:GetService(\"ServerScriptService\")";

/// Which runtime a bridge call goes to.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Side {
    Client,
    Server,
    /// Studio's edit DataModel (outside the test; no runtime there).
    Edit,
}

impl Side {
    fn datamodel(self) -> &'static str {
        match self {
            Side::Client => "Client",
            Side::Server => "Server",
            Side::Edit => "Edit",
        }
    }
}

/// Luau that calls a runtime's bridge and returns its answer as text.
pub fn bridge_code(side: Side, command: &str, arg: Option<&str>) -> String {
    let bridge = match side {
        Side::Client => {
            "game:GetService(\"Players\").LocalPlayer.PlayerScripts.PilotBloxShowcase.Bridge"
        }
        Side::Server | Side::Edit => {
            "game:GetService(\"ServerScriptService\").PilotBloxShowcase.Bridge"
        }
    };
    let arg = arg
        .map(|a| format!(", {}", lua_string(a)))
        .unwrap_or_default();
    format!(
        "local ok, result = pcall(function() return {bridge}:Invoke({}{arg}) end)\n\
if not ok then return \"error: \" .. tostring(result) end\n\
return tostring(result or \"\")",
        lua_string(command)
    )
}

/// A short Luau string literal (JSON's escapes are valid Luau).
fn lua_string(text: &str) -> String {
    serde_json::to_string(text).unwrap_or_else(|_| "\"\"".into())
}

/// A vertical phone in Studio's device simulator, at its real resolution, in
/// the play test's client (portrait, even for games that ask for landscape).
pub const DEVICE_CODE: &str = r#"local svc = game:GetService("StudioDeviceSimulatorService")
local name = "PilotBlox Clips Phone"
local ok, err = pcall(function()
	local id
	for _, d in svc:GetDeviceListAsync() do
		if svc:GetDeviceInfoAsync(d).Name == name then id = d end
	end
	if not id then
		id = svc:CreateDeviceAsync({ Name = name, Width = 1920, Height = 1080, PixelDensity = 400, DeviceForm = Enum.DeviceForm.Phone, ResolutionScale = 1 })
	end
	svc:SetDeviceAsync(id)
	task.wait(0.4)
	-- The phone turns only to an orientation the game's GUI allows: allow portrait first
	-- (a game made for landscape says LandscapeSensor and would stay sideways).
	game:GetService("Players").LocalPlayer.PlayerGui.ScreenOrientation = Enum.ScreenOrientation.Portrait
	task.wait(0.3)
	svc:SetOrientationAsync(Enum.ScreenOrientation.Portrait)
	svc:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.ActualResolution)
end)
task.wait(1)
if not ok then return "error: " .. tostring(err) end
return tostring(workspace.CurrentCamera.ViewportSize)"#;

/// Back to Studio's normal viewport (run in Edit after the test).
pub const STOP_DEVICE_CODE: &str = "pcall(function() game:GetService(\"StudioDeviceSimulatorService\"):StopSimulationAsync() end)\nreturn \"ok\"";

fn key_name(key: &str) -> bool {
    !key.is_empty() && key.len() <= 24 && key.chars().all(|c| c.is_ascii_alphanumeric())
}

/// A key action the driver asked for, as Studio's keyboard tool wants it:
/// `key:E`, `hold:W:600` (`hold:W+A:600` holds both) or `tap:Space:8`.
pub fn key_actions(action: &str) -> Option<Value> {
    let mut parts = action.trim().split(':');
    let kind = parts.next()?;
    let keys: Vec<&str> = parts.next()?.split('+').collect();
    if keys.is_empty() || keys.len() > 4 || !keys.iter().all(|k| key_name(k)) {
        return None;
    }
    match kind {
        "key" if keys.len() == 1 => Some(json!([{ "action": "keyPress", "key_code": keys[0] }])),
        "hold" => {
            let ms: u64 = parts.next()?.parse().ok()?;
            let mut steps: Vec<Value> = keys
                .iter()
                .map(|k| json!({ "action": "keyDown", "key_code": k }))
                .collect();
            steps.push(json!({ "action": "wait", "wait_time_ms": ms.clamp(50, 10_000) }));
            steps.extend(
                keys.iter()
                    .map(|k| json!({ "action": "keyUp", "key_code": k })),
            );
            Some(Value::Array(steps))
        }
        "tap" if keys.len() == 1 => {
            let times: u64 = parts.next()?.parse().ok()?;
            let steps: Vec<Value> = (0..times.clamp(1, 20))
                .flat_map(|_| {
                    [
                        json!({ "action": "keyPress", "key_code": keys[0] }),
                        json!({ "action": "wait", "wait_time_ms": 70 }),
                    ]
                })
                .collect();
            Some(Value::Array(steps))
        }
        _ => None,
    }
}

/// `AUTOGAMING_CLIP <unix ms> <label>[ | <hook>]` lines in Studio's output.
pub fn markers(output: &str) -> Vec<(u64, String)> {
    output
        .lines()
        .filter_map(|line| {
            let rest = &line[line.find("AUTOGAMING_CLIP ")? + "AUTOGAMING_CLIP ".len()..];
            let mut words = rest.splitn(2, ' ');
            let ms: u64 = words.next()?.trim().parse().ok()?;
            let label: String = words
                .next()
                .unwrap_or("")
                .trim()
                .chars()
                .take(140)
                .collect();
            Some((
                ms,
                if label.is_empty() {
                    "moment".into()
                } else {
                    label
                },
            ))
        })
        .collect()
}

/// A finished capture: the video, its first frame's time and its length.
#[derive(Debug, Clone, PartialEq)]
pub struct Capture {
    pub video: String,
    pub started_ms: u64,
    pub seconds: f64,
}

/// The video path, first-frame time and length of a finished capture.
pub fn capture_result(text: &str) -> Option<Capture> {
    let value: Value = serde_json::from_str(text.trim()).ok()?;
    let artifacts = value.get("artifacts")?;
    let video = artifacts.get("video")?.as_str()?.to_owned();
    let manifest = artifacts.get("manifest")?.as_str()?;
    let manifest: Value = serde_json::from_str(&std::fs::read_to_string(manifest).ok()?).ok()?;
    let started_ms = manifest.get("creation_timestamp_ms")?.as_u64()?;
    let seconds = manifest
        .pointer("/video/duration_seconds")
        .and_then(Value::as_f64)
        .unwrap_or(TAKE_LIMIT + 2.0);
    Some(Capture {
        video,
        started_ms,
        seconds,
    })
}

/// The markers that fell inside a capture.
pub fn within(markers: &BTreeSet<(u64, String)>, capture: &Capture) -> Vec<(u64, String)> {
    let end = capture.started_ms + (capture.seconds * 1000.0) as u64;
    markers
        .iter()
        .filter(|(ms, _)| *ms >= capture.started_ms && *ms <= end)
        .cloned()
        .collect()
}

/// A take reached its payoff when a marker with a hook (`label | hook`) fired.
/// A line of Studio's output worth showing the agent: errors, warnings and the
/// reasons Roblox gives (a module that failed to load says why on its own line).
pub fn is_problem(line: &str) -> bool {
    let lower = line.to_lowercase();
    !line.contains("AUTOGAMING_CLIP")
        && [
            "pilotblox",
            "error",
            "warn",
            "stack",
            "failed",
            "must ",
            "cannot",
            "can't",
            "unable",
            "infinite yield",
            "exception",
            "not a valid member",
            "attempt to",
        ]
        .iter()
        .any(|word| lower.contains(word))
}

pub fn has_payoff(markers: &[(u64, String)]) -> bool {
    markers.iter().any(|(_, label)| label.contains(" | "))
}

/// A hash of the game's code (`src/`, every file, in path order): the scenes
/// are studied again when it changes.
pub fn src_hash(root: &Path) -> String {
    fn walk(dir: &Path, base: &Path, files: &mut Vec<(String, PathBuf)>) {
        let Ok(entries) = std::fs::read_dir(dir) else {
            return;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_dir() {
                walk(&path, base, files);
            } else if let Ok(relative) = path.strip_prefix(base) {
                files.push((relative.to_string_lossy().replace('\\', "/"), path));
            }
        }
    }
    let src = root.join("src");
    let mut files = Vec::new();
    walk(&src, &src, &mut files);
    files.sort();
    let mut hasher = Sha256::new();
    for (name, path) in files {
        hasher.update(name.as_bytes());
        hasher.update([0]);
        // Line endings do not count: a checkout on another computer is the same code.
        let text = std::fs::read(&path).unwrap_or_default();
        hasher.update(
            text.iter()
                .copied()
                .filter(|b| *b != b'\r')
                .collect::<Vec<u8>>(),
        );
        hasher.update([0]);
    }
    hasher
        .finalize()
        .iter()
        .take(12)
        .map(|b| format!("{b:02x}"))
        .collect()
}

/// A version 2 driver lists its scenes (`scenes = {` in the file).
pub fn is_scene_driver(text: &str) -> bool {
    text.contains("scenes") && text.contains("version = 2")
}

/// Whether the game needs the agent's study before clips: no driver of
/// scenes yet ("missing"), or the code changed since it was written
/// ("changed"); else "current". A scene driver without a study file (written
/// by hand) is taken as current for the code it sits next to.
#[derive(Debug, Clone, Serialize, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct StudyCheck {
    pub needs_study: bool,
    pub reason: String,
}

pub fn study_check(root: &Path) -> StudyCheck {
    let driver = std::fs::read_to_string(root.join(OWN_DRIVER)).unwrap_or_default();
    let hash = src_hash(root);
    let check = |needs: bool, reason: &str| StudyCheck {
        needs_study: needs,
        reason: reason.into(),
    };
    if !is_scene_driver(&driver) {
        return check(true, "missing");
    }
    let studied = std::fs::read_to_string(root.join(STUDY_FILE))
        .ok()
        .and_then(|t| serde_json::from_str::<Value>(&t).ok())
        .and_then(|v| v.get("srcHash").and_then(Value::as_str).map(str::to_owned));
    match studied {
        Some(studied) if studied != hash => check(true, "changed"),
        Some(_) => check(false, "current"),
        None => {
            let _ = write_study(root);
            check(false, "current")
        }
    }
}

/// Records that the scenes were written for the code as it is now.
pub fn write_study(root: &Path) -> std::io::Result<()> {
    let seconds = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    std::fs::create_dir_all(root.join("pilotblox"))?;
    std::fs::write(
        root.join(STUDY_FILE),
        serde_json::to_string_pretty(&json!({ "srcHash": src_hash(root), "studiedAt": seconds }))?
            + "\n",
    )
}

fn text(error: StudioError) -> String {
    match error.code {
        "studio_not_open" => "Abra este jogo no Roblox Studio e tente de novo.".into(),
        "studio_unavailable" => format!("O Roblox Studio não está disponível: {}", error.message),
        "studio_timeout" => "O Roblox Studio não respondeu a tempo.".into(),
        "studio_not_connected" => "O Roblox Studio não se conectou ao PilotBlox. Deixe o jogo aberto no Studio, confira em Assistant > Settings se o servidor MCP está ligado e tente de novo.".into(),
        _ => format!("Roblox Studio: {}", error.message),
    }
}

/// The Studio window of this game, opening Studio on it when the game has ids.
fn studio_for(
    handle: &AppHandle,
    target: &Target,
    path: &Path,
    job: &Showcase,
) -> Result<String, String> {
    if let Ok(id) = studio::chosen(target.place_id) {
        return Ok(id);
    }
    if !target.has_ids {
        return Err("Abra este jogo no Roblox Studio (ou conecte-o a uma experiência na etapa Publicar) e tente de novo.".into());
    }
    let backend = handle.state::<Backend<SystemStore>>();
    backend.open_in_studio(path).map_err(|e| e.message)?;
    for _ in 0..36 {
        if job.cancelled() {
            return Err("cancelled".into());
        }
        std::thread::sleep(Duration::from_secs(5));
        if let Ok(id) = studio::chosen(target.place_id) {
            // Listed before its scripts can run: a moment more.
            std::thread::sleep(Duration::from_secs(5));
            return Ok(id);
        }
    }
    Err("O Roblox Studio não abriu este jogo a tempo. Abra-o e tente de novo.".into())
}

fn luau(id: &str, side: Side, code: &str) -> Result<String, String> {
    studio::tool(
        id,
        "execute_luau",
        json!({ "datamodel_type": side.datamodel(), "code": code }),
    )
    .map_err(text)
}

fn call(id: &str, side: Side, command: &str, arg: Option<&str>) -> String {
    luau(id, side, &bridge_code(side, command, arg)).unwrap_or_default()
}

/// The play test with the runtimes in: Studio's test started fresh (the
/// project's scripts copied in), the vertical phone set, both runtimes
/// answering. Returns what the driver says about itself.
fn start_test(
    id: &str,
    root: &Path,
    driver: &str,
    stage: &str,
    cancelled: &dyn Fn() -> bool,
) -> Result<Meta, String> {
    // A test left running is stopped first, so the scripts on disk are copied in.
    if studio::tool(id, "get_studio_state", json!({})).is_ok_and(|s| s.contains("Mode: Play")) {
        let _ = studio::tool(id, "start_stop_play", json!({ "is_start": false }));
        std::thread::sleep(Duration::from_secs(2));
    }
    studio::play_in(id, true, Some(root)).map_err(text)?;
    let mut ready = false;
    for _ in 0..40 {
        if cancelled() {
            return Err("cancelled".into());
        }
        let state = studio::tool(id, "get_studio_state", json!({})).map_err(text)?;
        if state.contains("Client") {
            ready = true;
            break;
        }
        std::thread::sleep(Duration::from_millis(1500));
    }
    if !ready {
        return Err("O teste no Studio não começou a tempo.".into());
    }
    // Let the game load its interface and the character spawn.
    std::thread::sleep(Duration::from_secs(4));
    let device = luau(id, Side::Client, DEVICE_CODE)?;
    if device.starts_with("error") {
        // Recording still works, only in Studio's own window shape.
        eprintln!("PilotBlox showcase: device simulator: {device}");
    }
    let server = luau(
        id,
        Side::Server,
        &inject_code(SERVER_PARENT, "Script", &server_source(stage)),
    )?;
    if let Some(error) = server.trim().strip_prefix("error:") {
        return Err(format!("O palco do servidor falhou ao carregar:{error}"));
    }
    let client = luau(
        id,
        Side::Client,
        &inject_code(CLIENT_PARENT, "LocalScript", &client_source(driver)),
    )?;
    if let Some(error) = client.trim().strip_prefix("error:") {
        return Err(format!("O roteiro de vitrine falhou ao carregar:{error}"));
    }
    let meta = parse_meta(&call(id, Side::Client, "meta", None))
        .map_err(|e| format!("O roteiro de vitrine falhou ao carregar: {e}"))?;
    call(id, Side::Client, "start", None);
    call(id, Side::Server, "start", None);
    Ok(meta)
}

/// Stops the test and puts Studio's viewport back.
fn end_test(id: &str) {
    call(id, Side::Client, "stop", None);
    let _ = studio::tool(id, "start_stop_play", json!({ "is_start": false }));
    std::thread::sleep(Duration::from_millis(1500));
    let _ = luau(id, Side::Edit, STOP_DEVICE_CODE);
}

/// Runs one action of the driver: keys through Studio's keyboard tool, a
/// stage cue through the server runtime. Returns the cue's answer.
fn act(id: &str, action: &str) -> Option<String> {
    if let Some(cue) = action.strip_prefix("stage:") {
        return Some(call(id, Side::Server, "cue", Some(cue)));
    }
    if let Some(actions) = key_actions(action) {
        let _ = studio::tool(
            id,
            "user_keyboard_input",
            json!({ "datamodel_type": "Client", "actions": actions }),
        );
    }
    None
}

/// Before a take: the driver's own way into the action (spawning, walking
/// to it), until it says it is ready.
fn warm_up(id: &str, cancelled: &dyn Fn() -> bool) -> bool {
    // By time, not by calls: a driver that answers fast still gets its 45 seconds.
    let started = Instant::now();
    while started.elapsed() < WARM_UP {
        if cancelled() {
            return false;
        }
        if call(id, Side::Client, "ready", None) == "yes" {
            return true;
        }
        let action = call(id, Side::Client, "step", None);
        if !action.is_empty() && !action.starts_with("error") {
            act(id, &action);
        }
    }
    false
}

/// What the client runtime measured during a take (see `showcase_client.luau`).
#[derive(Debug, Clone, Default, Deserialize, Serialize, PartialEq)]
#[serde(rename_all = "camelCase", default)]
pub struct Metrics {
    pub samples: u32,
    /// Share of samples with the subject on screen and not behind a wall.
    pub visible: f64,
    /// Share of samples with the subject near the middle of the screen.
    pub centered: f64,
    /// Longest stretch, in seconds, with the subject off screen or hidden.
    pub longest_hidden: f64,
    /// Seconds the avatar pushed against something without moving.
    pub stuck: f64,
    /// Where the subject was on screen: [unix ms, x, y], 0 to 1 from the top left.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub track: Vec<[f64; 3]>,
    /// Where the game drew big text or buttons: [x, y, width, height], 0 to 1.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub game_ui: Vec<[f64; 4]>,
}

/// The problems in a take's measurements that make it unusable (empty: none).
pub fn metric_problems(metrics: &Metrics) -> Vec<String> {
    let mut problems = Vec::new();
    if metrics.samples < 10 {
        return problems;
    }
    if metrics.visible < 0.9 || metrics.longest_hidden > 1.0 {
        problems.push(format!(
            "o assunto ficou fora da tela ou escondido em {:.0}% da tomada (até {:.1} s seguidos)",
            (1.0 - metrics.visible) * 100.0,
            metrics.longest_hidden
        ));
    }
    if metrics.centered < 0.6 {
        problems.push(format!(
            "o assunto ficou longe do centro em {:.0}% da tomada",
            (1.0 - metrics.centered) * 100.0
        ));
    }
    if metrics.stuck > 1.0 {
        problems.push(format!(
            "o avatar ficou {:.1} s empurrando algo sem sair do lugar",
            metrics.stuck
        ));
    }
    problems
}

/// One recorded take of a scene.
#[derive(Debug, Clone)]
pub struct Take {
    pub scene: Scene,
    pub attempt: u32,
    pub capture: Capture,
    pub markers: Vec<(u64, String)>,
    /// "done" when the driver ended it, else "timeout".
    pub ended: String,
    pub actions: u32,
    pub metrics: Option<Metrics>,
    pub critique: Option<Value>,
}

/// Records one take: prepare, start the capture, run the driver until it is
/// done (or the scene's time runs out), stop, reset.
fn record_take(
    id: &str,
    scene: &Scene,
    attempt: u32,
    cancelled: &dyn Fn() -> bool,
) -> Result<Take, String> {
    if !warm_up(id, cancelled) {
        return Err(if cancelled() {
            "cancelled".into()
        } else {
            "o jogo nunca ficou pronto para a cena (driver.ready() continuou falso)".into()
        });
    }
    let prepared = call(id, Side::Server, "prepare", Some(&scene.id));
    if prepared.starts_with("error") {
        call(id, Side::Server, "reset", Some(&scene.id));
        return Err(format!("o palco não preparou a cena: {prepared}"));
    }
    std::thread::sleep(Duration::from_millis(600));
    call(id, Side::Client, "begin", Some(&scene.id));
    studio::bring_to_front(id);
    studio::tool(
        id,
        "video_capture",
        json!({ "datamodel_type": "Client", "is_start": true }),
    )
    .map_err(text)?;
    let started = Instant::now();
    let limit = Duration::from_secs_f64((scene.seconds + 10.0).min(TAKE_LIMIT));
    let mut ended = "timeout";
    let mut actions = 0;
    while started.elapsed() < limit && !cancelled() {
        let action = call(id, Side::Client, "step", None);
        if action == "done" {
            ended = "done";
            break;
        }
        if !action.is_empty() && !action.starts_with("error") {
            actions += 1;
            act(id, &action);
        }
    }
    let stopped = studio::tool(
        id,
        "video_capture",
        json!({ "datamodel_type": "Client", "is_start": false }),
    )
    .map_err(text)?;
    let metrics = serde_json::from_str::<Metrics>(&call(id, Side::Client, "metrics", None)).ok();
    call(id, Side::Client, "finish", Some(&scene.id));
    call(id, Side::Server, "reset", Some(&scene.id));
    let capture = capture_result(&stopped)
        .ok_or_else(|| "O Roblox Studio não entregou a gravação da cena.".to_owned())?;
    let output = studio::tool(id, "get_console_output", json!({})).unwrap_or_default();
    let seen: BTreeSet<(u64, String)> = markers(&output).into_iter().collect();
    Ok(Take {
        scene: scene.clone(),
        attempt,
        markers: within(&seen, &capture),
        capture,
        ended: ended.into(),
        actions,
        metrics,
        critique: None,
    })
}

/// The clips service's critique of a take (score 1 to 5, notes, retake, framing).
fn critique(key: &str, take: &Take) -> Option<Value> {
    crate::clips::post_json(
        key,
        "/api/clips/critique",
        &json!({
            "path": take.capture.video,
            "startedMs": take.capture.started_ms,
            "scene": take.scene,
            "markers": take.markers.iter().map(|(ms, label)| json!({ "ms": ms, "label": label })).collect::<Vec<_>>(),
            "metrics": take.metrics.as_ref().map(|m| json!({ "samples": m.samples, "visible": m.visible, "centered": m.centered, "longestHidden": m.longest_hidden, "stuck": m.stuck })),
        }),
    )
    .ok()
}

fn remove_capture(take: &Take) {
    if let Some(folder) = Path::new(&take.capture.video).parent() {
        let _ = std::fs::remove_dir_all(folder);
    }
}

/// Runs an agent on the game for a scene fix and reports when it ends.
pub trait Agent {
    /// Starts a run with this task; returns its id.
    fn start(&self, task: &str) -> Result<String, String>;
    /// None while the run works; its final text when done; an error when it failed or stopped.
    fn poll(&self, id: &str) -> Result<Option<String>, String>;
    fn stop(&self, id: &str);
}

/// The agent of the open app: PilotBlox's or the creator's own account, as for any task.
struct AppAgent<'a> {
    handle: &'a AppHandle,
    path: PathBuf,
}

/// The session states in which a run is still working.
const OPEN: [&str; 5] = [
    "queued",
    "running",
    "waiting_tool",
    "waiting_approval",
    "paused",
];

impl Agent for AppAgent<'_> {
    fn start(&self, task: &str) -> Result<String, String> {
        let reply = crate::start_agent(self.handle, task, "showcase_study", &self.path)?;
        reply
            .get("id")
            .and_then(Value::as_str)
            .map(str::to_owned)
            .ok_or_else(|| "o servidor não devolveu a sessão do agente".to_owned())
    }

    fn poll(&self, id: &str) -> Result<Option<String>, String> {
        let backend = self.handle.state::<Backend<SystemStore>>();
        let progress = backend
            .session(&pilotblox_roblox::http::UreqTransport::new(), id)
            .map_err(|e| e.message)?;
        let status = progress
            .get("status")
            .and_then(Value::as_str)
            .unwrap_or("running");
        let text = progress
            .get("finalText")
            .and_then(Value::as_str)
            .unwrap_or_default()
            .to_owned();
        match status {
            s if OPEN.contains(&s) => Ok(None),
            "done" => Ok(Some(text)),
            other => Err(format!(
                "a sessão do agente terminou como {other}{}",
                if text.is_empty() {
                    String::new()
                } else {
                    format!(": {}", text.chars().take(200).collect::<String>())
                }
            )),
        }
    }

    fn stop(&self, id: &str) {
        crate::own_claude::request_stop(id);
        let backend = self.handle.state::<Backend<SystemStore>>();
        let _ = backend.stop_session(&pilotblox_roblox::http::UreqTransport::new(), id);
    }
}

/// Longest an agent fix may take before the session gives up on it.
const FIX_LIMIT: Duration = Duration::from_secs(25 * 60);
/// Where a scene's failure goes for the agent (a project file it can read; removed after).
const FIX_DIR: &str = "pilotblox/fix";

/// The Studio window a session records in, for the agent's takes while it fixes a
/// scene of that game (two Studio windows open must not make it look for the game).
static ACTIVE: Mutex<Option<(PathBuf, String)>> = Mutex::new(None);

fn same_folder(a: &Path, b: &Path) -> bool {
    let canon = |p: &Path| std::fs::canonicalize(p).unwrap_or_else(|_| p.to_path_buf());
    canon(a) == canon(b)
}

/// The Studio window the agent's take must use: the session's, while one runs on this game.
fn active_studio(root: &Path) -> Option<String> {
    ACTIVE
        .lock()
        .ok()?
        .as_ref()
        .filter(|(path, _)| same_folder(path, root))
        .map(|(_, id)| id.clone())
}

/// The lines of a script around each mention of the scene (what the agent fixes).
fn mentions(text: &str, id: &str, around: usize, max: usize) -> String {
    let lines: Vec<&str> = text.lines().collect();
    let quoted = format!("\"{id}\"");
    let mut keep = vec![false; lines.len()];
    for (index, line) in lines.iter().enumerate() {
        if line.contains(&quoted) {
            let end = (index + around + 1).min(lines.len());
            keep[index.saturating_sub(around)..end].fill(true);
        }
    }
    let mut out = Vec::new();
    let mut gap = false;
    for (index, line) in lines.iter().enumerate() {
        if keep[index] {
            if gap && !out.is_empty() {
                out.push("…".to_owned());
            }
            out.push(format!("{:>4}  {line}", index + 1));
            gap = false;
        } else {
            gap = true;
        }
    }
    out.truncate(max);
    out.join("\n")
}

/// The failure of a scene as the agent reads it: why it failed, the best take
/// (markers, measurements, where the subject was on screen, the game's own text
/// on screen, what the critique saw) and the scene's lines in the scripts.
pub fn failure_report(
    scene: &Scene,
    round: u32,
    failure: &Failure,
    driver: &str,
    stage: &str,
) -> String {
    let mut text = format!(
        "# Consertar a cena \"{}\" ({})\n\nRodada {round} de {}. Pedido do criador: {}.\n\n## Por que reprovou\n\n",
        scene.id,
        scene.title,
        showcase_bar::MAX_FIXES,
        failure.hint.filter(|h| !h.is_empty()).unwrap_or("nenhum")
    );
    for problem in failure.problems {
        text.push_str(&format!("- {problem}\n"));
    }
    if scene.subject.is_empty() || scene.promise.is_empty() {
        // Without them the critique judges the avatar and the hook's own words.
        text.push_str("- a cena não declara `subject` e `promise` na sua entrada do roteiro: a crítica supõe que o assunto é o avatar e cobra o gancho ao pé da letra. Declare o que a câmera deve mostrar no momento principal (`subject`, por exemplo \"a abóbora e o meteoro\") e o que o espectador vê no desfecho (`promise`), só o que a cena mostra de verdade\n");
    }
    text.push_str(&format!(
        "\n## A cena no roteiro\n\n```json\n{}\n```\n",
        serde_json::to_string_pretty(scene).unwrap_or_default()
    ));
    if let Some(take) = failure.take {
        let at = |ms: u64| (ms as f64 - take.capture.started_ms as f64) / 1000.0;
        text.push_str(&format!(
            "\n## A melhor tomada\n\n- duração: {:.1} s; terminou por {} com {} ações\n- marcadores: {}\n",
            take.capture.seconds,
            if take.ended == "done" { "\"done\"" } else { "tempo esgotado" },
            take.actions,
            if take.markers.is_empty() {
                "nenhum".to_owned()
            } else {
                take.markers
                    .iter()
                    .map(|(ms, label)| format!("{:.1} s {label}", at(*ms)))
                    .collect::<Vec<_>>()
                    .join("; ")
            }
        ));
        if let Some(metrics) = &take.metrics {
            text.push_str(&format!(
                "- medições: assunto visível {:.0}%, perto do centro {:.0}%, até {:.1} s seguidos escondido, avatar preso {:.1} s\n",
                metrics.visible * 100.0,
                metrics.centered * 100.0,
                metrics.longest_hidden,
                metrics.stuck
            ));
            if !metrics.track.is_empty() {
                let mut last = -1.0;
                let points: Vec<String> = metrics
                    .track
                    .iter()
                    .filter_map(|[ms, x, y]| {
                        let t = at(*ms as u64);
                        (t >= last + 1.0).then(|| {
                            last = t;
                            format!("{t:.0} s ({x:.2}, {y:.2})")
                        })
                    })
                    .take(30)
                    .collect();
                text.push_str(&format!(
                    "- assunto na tela (x, y de 0 a 1 a partir do canto de cima à esquerda; 0,5 é o meio): {}\n",
                    points.join("; ")
                ));
            }
            if !metrics.game_ui.is_empty() {
                let boxes: Vec<String> = metrics
                    .game_ui
                    .iter()
                    .take(8)
                    .map(|[x, y, w, h]| format!("({x:.2}, {y:.2}, {w:.2} x {h:.2})"))
                    .collect();
                text.push_str(&format!(
                    "- textos e botões grandes do jogo na tela (x, y, largura x altura): {}\n",
                    boxes.join("; ")
                ));
            }
        }
        if let Some(critique) = &take.critique {
            text.push_str(&format!(
                "- crítica dos quadros: nota {}; {}{}\n",
                critique
                    .get("score")
                    .map(Value::to_string)
                    .unwrap_or_default(),
                critique
                    .get("notes")
                    .and_then(Value::as_str)
                    .unwrap_or_default(),
                critique
                    .get("seen")
                    .and_then(Value::as_str)
                    .map(|seen| format!("; o que os quadros mostram: {seen}"))
                    .unwrap_or_default()
            ));
        }
    }
    let lines = mentions(driver, &scene.id, 14, 160);
    if !lines.is_empty() {
        text.push_str(&format!(
            "\n## Trechos de {OWN_DRIVER} que citam a cena\n\n```lua\n{lines}\n```\n"
        ));
    }
    let lines = mentions(stage, &scene.id, 10, 80);
    if !lines.is_empty() {
        text.push_str(&format!(
            "\n## Trechos de {OWN_STAGE} que citam a cena\n\n```lua\n{lines}\n```\n"
        ));
    }
    text
}

/// The task the agent gets to fix one scene (its skill has the section "Consertar uma cena").
pub fn fix_task(scene: &Scene, round: u32, report: &str) -> String {
    format!(
        "Consertar cena: a cena \"{}\" ({}) reprovou na barra de qualidade dos clipes automáticos (rodada {round} de {}). Leia {report} (por que reprovou, a melhor tomada e os trechos da cena), reescreva só essa cena em {OWN_DRIVER} (a entrada dela declara subject e promise) e, se precisar, em {OWN_STAGE}, prove com showcase_take até ela passar (\"passes\": true) e só então termine. Se não conseguir, devolva os dois arquivos como estavam e diga por quê.",
        scene.id,
        scene.title,
        showcase_bar::MAX_FIXES
    )
}

/// The recording session in Studio, as the bar's [`Director`]: one play test at
/// a time (restarted after the agent changes the scripts), every take
/// critiqued and written to the scene's history.
struct Live<'a> {
    id: String,
    root: PathBuf,
    job: &'a Showcase,
    key: String,
    agent: Option<&'a dyn Agent>,
    playing: bool,
    driver: String,
    stage: String,
    history: History,
    /// The scripts before the first fix of each scene, to put back if the fixes fail.
    saved: Vec<(String, String, String)>,
    /// Scenes left to record and fixes made, for the time estimate.
    left: u32,
    /// The scenes as the driver on disk declares them now (a fix may change a hook or a subject).
    scenes: Vec<Scene>,
}

impl Live<'_> {
    fn ensure_test(&mut self) -> Result<(), String> {
        if self.playing {
            return Ok(());
        }
        // The agent may have changed the scripts: always the ones on disk.
        self.driver = std::fs::read_to_string(self.root.join(OWN_DRIVER)).unwrap_or_default();
        self.stage = std::fs::read_to_string(self.root.join(OWN_STAGE)).unwrap_or_default();
        let job = self.job;
        match start_test(&self.id, &self.root, &self.driver, &self.stage, &|| {
            job.cancelled()
        }) {
            Ok(meta) => self.scenes = meta.scenes,
            Err(error) => {
                end_test(&self.id);
                return Err(error);
            }
        }
        self.playing = true;
        Ok(())
    }

    fn end(&mut self) {
        if self.playing {
            end_test(&self.id);
            self.playing = false;
        }
    }

    fn hash(&self, scene: &Scene) -> String {
        showcase_bar::scene_hash(scene, &self.driver, &self.stage)
    }

    fn estimate(&self, extra: u32) {
        self.job.set(|s| s.eta = self.left * 100 + extra);
    }
}

impl Director for Live<'_> {
    fn cancelled(&self) -> bool {
        self.job.cancelled()
    }

    fn take(&mut self, scene: &Scene, attempt: u32) -> Result<Take, String> {
        if let Err(error) = self.ensure_test() {
            self.end();
            return Err(error);
        }
        // After a fix, the scene as the driver declares it now: its hook, subject and
        // promise go to the critique and the clip, and its hash to the history.
        let scene = &self
            .scenes
            .iter()
            .find(|current| current.id == scene.id)
            .cloned()
            .unwrap_or_else(|| scene.clone());
        let mut take = record_take(&self.id, scene, attempt, &|| self.job.cancelled())?;
        take.critique = critique(&self.key, &take);
        let hash = self.hash(scene);
        self.history
            .record(&scene.id, Tried::of(&take, &hash, "session"));
        self.history.save(&self.root);
        Ok(take)
    }

    fn fix(&mut self, scene: &Scene, round: u32, failure: &Failure) -> Result<String, String> {
        let agent = self
            .agent
            .ok_or_else(|| "o agente não está disponível nesta geração".to_owned())?;
        self.end();
        if !self.saved.iter().any(|(id, _, _)| id == &scene.id) {
            self.saved
                .push((scene.id.clone(), self.driver.clone(), self.stage.clone()));
        }
        let folder = self.root.join(FIX_DIR);
        let _ = std::fs::create_dir_all(&folder);
        let file = format!("{FIX_DIR}/{}.md", scene.id);
        std::fs::write(
            self.root.join(&file),
            failure_report(scene, round, failure, &self.driver, &self.stage),
        )
        .map_err(|e| e.to_string())?;
        self.estimate(8 * 60);
        let outcome = (|| {
            let run = agent.start(&fix_task(scene, round, &file))?;
            let started = Instant::now();
            loop {
                if self.job.cancelled() || started.elapsed() > FIX_LIMIT {
                    agent.stop(&run);
                    return Err(if self.job.cancelled() {
                        "cancelado".to_owned()
                    } else {
                        "o agente passou de 25 min no conserto".to_owned()
                    });
                }
                match agent.poll(&run) {
                    Ok(Some(text)) => return Ok(text),
                    Ok(None) => std::thread::sleep(Duration::from_secs(5)),
                    Err(error) => return Err(error),
                }
            }
        })();
        let _ = std::fs::remove_file(self.root.join(&file));
        let _ = std::fs::remove_dir(&folder);
        // The agent's own takes are in the history now.
        self.history = History::load(&self.root);
        outcome
    }

    fn restore(&mut self, scene: &Scene) {
        let saved = self
            .saved
            .iter()
            .find(|(id, _, _)| id == &scene.id)
            .cloned();
        if let Some((_, driver, stage)) = saved {
            let changed = std::fs::read_to_string(self.root.join(OWN_DRIVER))
                .ok()
                .as_ref()
                != Some(&driver)
                || std::fs::read_to_string(self.root.join(OWN_STAGE)).unwrap_or_default() != stage;
            if changed {
                self.end();
                let _ = std::fs::write(self.root.join(OWN_DRIVER), &driver);
                if !stage.is_empty() || self.root.join(OWN_STAGE).exists() {
                    let _ = std::fs::write(self.root.join(OWN_STAGE), &stage);
                }
            }
        }
    }

    fn discard(&mut self, take: Take) {
        remove_capture(&take);
    }

    fn progress(&mut self, progress: Progress) {
        match progress {
            Progress::Recording { scene, attempt } => {
                self.estimate(0);
                self.job.set(|s| {
                    s.step = "recording".into();
                    s.scene = Some(scene.title.clone());
                    s.take = attempt;
                });
            }
            Progress::Fixing { scene, round } => self.job.set(|s| {
                s.step = "fixing".into();
                s.scene = Some(scene.title.clone());
                s.round = round;
            }),
            Progress::Done { report, passed } => {
                self.left = self.left.saturating_sub(1);
                self.job.set(|s| {
                    s.segment += 1;
                    if passed {
                        s.approved += 1;
                    }
                    match s.scenes.iter_mut().find(|r| r.id == report.id) {
                        Some(old) => {
                            old.takes += report.takes;
                            if passed {
                                *old = SceneReport {
                                    takes: old.takes,
                                    ..report.clone()
                                };
                            }
                        }
                        None => s.scenes.push(report.clone()),
                    }
                });
            }
        }
    }
}

/// What the creator asked for: N clips of the game, or one scene again (from its button).
#[derive(Debug, Clone, Default)]
pub struct Request {
    pub count: u32,
    pub prompt: Option<String>,
    /// Only this scene (its id), recorded even if the history rejected it.
    pub scene: Option<String>,
    /// The agent fixes the scene before it is recorded.
    pub fix: bool,
    /// What the creator wants from the fix.
    pub hint: Option<String>,
    /// The recording the new take joins (and the clip it may replace).
    pub recording: Option<String>,
    pub clip: Option<String>,
}

/// The import body for the clips service: one segment per take, with its scene,
/// critique (a hook rewritten to match the picture), where the subject was on
/// screen and the game's own text, plus every scene's report.
pub fn takes_body(
    target: &Target,
    request: &Request,
    takes: &[Take],
    reports: &[SceneReport],
) -> Value {
    json!({
        "gameName": target.name,
        "description": target.description,
        "count": request.count.clamp(1, MAX_CLIPS),
        "prompt": request.prompt.clone().unwrap_or_default(),
        "path": target.root,
        "scenes": reports,
        "replace": request.recording.as_ref().map(|recording| json!({ "recording": recording, "clip": request.clip })),
        "segments": takes.iter().map(|take| json!({
            "path": take.capture.video,
            "startedMs": take.capture.started_ms,
            "scene": { "id": take.scene.id, "title": take.scene.title, "hook": take.scene.hook, "seconds": take.scene.seconds },
            "take": take.attempt,
            "score": take.critique.as_ref().and_then(|c| c.get("score")).cloned(),
            "notes": take.critique.as_ref().and_then(|c| c.get("notes")).cloned(),
            "framing": take.critique.as_ref().and_then(|c| c.get("framing")).cloned(),
            "hook": take.critique.as_ref().and_then(|c| c.get("hook")).cloned(),
            "track": take.metrics.as_ref().map(|m| &m.track),
            "gameUi": take.metrics.as_ref().map(|m| &m.game_ui),
        })).collect::<Vec<_>>(),
        "markers": takes.iter().flat_map(|take| take.markers.iter().map(|(ms, label)| json!({ "ms": ms, "label": label }))).collect::<Vec<_>>(),
    })
}

/// The scenes this session records, in order, and the reports of those the
/// history left out (the study could not prove them).
/// The scenes to record, in order, and the ones their history rejected (with why).
type Ordered = (Vec<Scene>, Vec<(Scene, String)>);

fn session_order(
    meta: &Meta,
    request: &Request,
    history: &History,
    driver: &str,
    stage: &str,
) -> Result<Ordered, String> {
    if let Some(only) = &request.scene {
        let scene = meta
            .scenes
            .iter()
            .find(|s| &s.id == only)
            .cloned()
            .ok_or_else(|| {
                format!("O roteiro não tem mais a cena \"{only}\". Estude o jogo de novo.")
            })?;
        return Ok((vec![scene], Vec::new()));
    }
    Ok(history.order(&meta.scenes, |scene| {
        showcase_bar::scene_hash(scene, driver, stage)
    }))
}

/// A whole generation in one Studio window: the scenes in order until the
/// clips asked for pass the bar (fixing or replacing the ones that fail), then
/// the passing takes go to the clips service. Returns the recording's id.
pub fn generate(
    id: &str,
    job: &Showcase,
    key: &str,
    target: &Target,
    request: &Request,
    agent: Option<&dyn Agent>,
) -> Result<String, String> {
    let driver = std::fs::read_to_string(target.root.join(OWN_DRIVER))
        .ok()
        .filter(|text| is_scene_driver(text))
        .ok_or_else(|| {
            "Este jogo ainda não tem cenas. O PilotBlox precisa estudar o jogo antes de gravar: entre na sua conta e clique em Gerar de novo.".to_owned()
        })?;
    let stage = std::fs::read_to_string(target.root.join(OWN_STAGE)).unwrap_or_default();
    if let Ok(mut active) = ACTIVE.lock() {
        *active = Some((target.root.clone(), id.to_owned()));
    }
    let mut live = Live {
        id: id.to_owned(),
        root: target.root.clone(),
        job,
        key: key.to_owned(),
        agent,
        playing: false,
        driver: driver.clone(),
        stage: stage.clone(),
        history: History::load(&target.root),
        saved: Vec::new(),
        left: 0,
        scenes: Vec::new(),
    };
    job.set(|s| s.step = "loading".into());
    let outcome = (|| {
        live.ensure_test()?;
        let meta = parse_meta(&call(id, Side::Client, "meta", None))?;
        if meta.version < 2 || meta.scenes.is_empty() {
            return Err(
                "O roteiro deste jogo não lista cenas. Clique em Estudar o jogo de novo."
                    .to_owned(),
            );
        }
        let (order, rejected) = session_order(&meta, request, &live.history, &driver, &stage)?;
        let count = if request.scene.is_some() {
            1
        } else {
            request.count
        };
        live.left = (order.len() as u32).min(count + 2);
        job.set(|s| s.segments = (order.len() + rejected.len()) as u32);
        let (takes, reports) =
            if let Some(scene) = order.first().filter(|_| request.scene.is_some()) {
                let fixes = if request.fix {
                    showcase_bar::MAX_FIXES
                } else {
                    0
                };
                let directed = showcase_bar::direct_scene(
                    &mut live,
                    scene,
                    fixes,
                    request.hint.as_deref(),
                    request.fix,
                    &[],
                );
                (directed.take.into_iter().collect(), vec![directed.report])
            } else {
                showcase_bar::direct(&mut live, &order, &rejected, count, showcase_bar::MAX_FIXES)
            };
        Ok((takes, reports, meta))
    })();
    live.end();
    if let Ok(mut active) = ACTIVE.lock() {
        *active = None;
    }
    let (takes, reports, meta) = outcome?;
    if job.cancelled() {
        for take in &takes {
            remove_capture(take);
        }
        return Err("cancelled".into());
    }
    let warning = warning(request, takes.len(), &meta, &reports);
    job.set(|s| {
        s.scenes = reports.clone();
        s.warning = warning.clone();
    });
    if takes.is_empty() {
        let why: Vec<String> = reports
            .iter()
            .take(4)
            .map(|r| format!("{}: {}", r.title, r.reason))
            .collect();
        return Err(format!(
            "Nenhuma cena passou na barra de qualidade. {}",
            why.join(" · ")
        ));
    }
    let body = takes_body(target, request, &takes, &reports);
    job.set(|s| s.step = "importing".into());
    let recording = crate::clips::post_json(key, "/api/clips/studio", &body);
    if recording.is_err() {
        for take in &takes {
            remove_capture(take);
        }
    }
    Ok(recording?
        .get("id")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_owned())
}

/// What the creator must know when fewer clips came out than asked for, or the driver is thin.
pub fn warning(
    request: &Request,
    made: usize,
    meta: &Meta,
    reports: &[SceneReport],
) -> Option<String> {
    if request.scene.is_some() {
        return None;
    }
    let mut parts = Vec::new();
    if made < request.count as usize {
        parts.push(format!(
            "Saíram {made} de {} clipes: as outras cenas não passaram na barra (veja o motivo de cada uma abaixo).",
            request.count
        ));
    }
    // Scenes that work: every scene of the driver but the ones that failed here
    // (one not tried yet may still pass). Fewer than 3 make repetitive clips.
    let failed = reports.iter().filter(|r| r.state == "failed").count();
    let usable = meta.scenes.len().saturating_sub(failed);
    if usable < 3 {
        parts.push(format!(
            "O roteiro tem só {usable} {} de {} que {} na barra. Use \"Consertar cena com IA\" nas que falharam ou estude o jogo de novo para ter mais cenas.",
            if usable == 1 { "cena" } else { "cenas" },
            meta.scenes.len(),
            if usable == 1 { "passa" } else { "passam" }
        ));
    }
    (!parts.is_empty()).then(|| parts.join(" "))
}

fn session(
    handle: &AppHandle,
    job: &Showcase,
    path: &Path,
    request: &Request,
) -> Result<String, String> {
    let backend = handle.state::<Backend<SystemStore>>();
    let target = backend.showcase_target(path).map_err(|e| e.message)?;
    job.set(|s| {
        s.game = Some(target.name.clone());
        s.step = "studio".into();
    });
    let key = crate::clips::ensure(handle)?;
    let id = studio_for(handle, &target, path, job)?;
    let agent = AppAgent {
        handle,
        path: path.to_path_buf(),
    };
    generate(&id, job, &key, &target, request, Some(&agent))
}

/// The agent's `showcase_take` (while it studies a game): a fresh play test
/// with the project's driver and stage, one take of `scene` (none: only the
/// scene list), the markers that fired, the critique, then the test stops.
pub fn agent_take(root: &Path, place_id: Option<u64>, scene: &str) -> Result<Value, String> {
    if !cfg!(windows) {
        return Err("showcase takes need Roblox Studio on Windows".into());
    }
    // While a session records this game, its Studio window (the agent is fixing one of its scenes).
    let id = match active_studio(root) {
        Some(id) => id,
        None => studio::chosen(place_id).map_err(|e| e.message)?,
    };
    take_in(&id, root, scene)
}

/// [`agent_take`] in one known Studio window.
pub fn take_in(id: &str, root: &Path, scene: &str) -> Result<Value, String> {
    let id = id.to_owned();
    let driver = std::fs::read_to_string(root.join(OWN_DRIVER))
        .map_err(|_| format!("write {OWN_DRIVER} first"))?;
    let stage = std::fs::read_to_string(root.join(OWN_STAGE)).unwrap_or_default();
    let never = || false;
    let meta = match start_test(&id, root, &driver, &stage, &never) {
        Ok(meta) => meta,
        Err(error) => {
            let output = studio::tool(&id, "get_console_output", json!({})).unwrap_or_default();
            end_test(&id);
            return Err(format!("{error}\n{}", tail(&output, 1500)));
        }
    };
    let scenes: Vec<&str> = meta.scenes.iter().map(|s| s.id.as_str()).collect();
    let Some(chosen) = meta.scenes.iter().find(|s| s.id == scene).cloned() else {
        end_test(&id);
        return Ok(
            json!({ "version": meta.version, "scenes": meta.scenes, "note": if scene.is_empty() { "no scene asked: these are the driver's scenes" } else { "no scene with this id" } }),
        );
    };
    let take = record_take(&id, &chosen, 1, &never);
    let output = studio::tool(&id, "get_console_output", json!({})).unwrap_or_default();
    end_test(&id);
    let mut take = take?;
    let key = APP
        .get()
        .and_then(|handle| crate::clips::ensure(handle).ok())
        .or_else(|| {
            std::env::var("PILOTBLOX_CLIPS_KEY")
                .ok()
                .filter(|_| cfg!(test))
        });
    take.critique = key.as_deref().and_then(|key| critique(key, &take));
    remove_capture(&take);
    // Every take of the agent counts in the scene's history (the proof the study needs).
    let mut history = History::load(root);
    let hash = showcase_bar::scene_hash(&chosen, &driver, &stage);
    history.record(&chosen.id, Tried::of(&take, &hash, "study"));
    history.save(root);
    let bar = showcase_bar::take_problems(&take);
    let standing = match history.standing(&chosen.id, &hash) {
        Standing::Approved => "approved: the scene has the proof it needs".to_owned(),
        Standing::Unproven => {
            "unproven: take it again (3 takes of the final code are the proof)".to_owned()
        }
        Standing::Rejected(why) => format!("rejected: {why}"),
    };
    let problems: Vec<&str> = output.lines().filter(|l| is_problem(l)).take(30).collect();
    Ok(json!({
        "scenes": scenes,
        "scene": chosen.id,
        "ended": take.ended,
        "seconds": take.capture.seconds,
        "actions": take.actions,
        "markers": take.markers.iter().map(|(ms, label)| json!({ "at": format!("{:.1}s", (*ms as f64 - take.capture.started_ms as f64) / 1000.0), "label": label })).collect::<Vec<_>>(),
        "payoff": has_payoff(&take.markers),
        "passes": bar.is_empty(),
        "barProblems": bar,
        "proof": standing,
        "metrics": take.metrics.as_ref().map(|m| json!({ "samples": m.samples, "visible": m.visible, "centered": m.centered, "longestHidden": m.longest_hidden, "stuck": m.stuck })),
        "metricProblems": take.metrics.as_ref().map(metric_problems).unwrap_or_default(),
        "critique": take.critique,
        "problems": problems,
    }))
}

fn tail(text: &str, chars: usize) -> String {
    let count = text.chars().count();
    text.chars().skip(count.saturating_sub(chars)).collect()
}

/// Starts a generation: `count` clips of the game, or (with `scene`) that one
/// scene again, fixed by the agent first with `fix` (the scene buttons), its
/// take joining `recording` and replacing `clip` if it ends up better.
#[tauri::command]
#[allow(clippy::too_many_arguments)]
pub fn showcase_start(
    handle: AppHandle,
    job: State<'_, Showcase>,
    path: PathBuf,
    count: u32,
    prompt: Option<String>,
    scene: Option<String>,
    fix: Option<bool>,
    hint: Option<String>,
    recording: Option<String>,
    clip: Option<String>,
) -> Result<Status, String> {
    if !cfg!(windows) {
        return Err("A geração automática de clipes precisa do Roblox Studio no Windows.".into());
    }
    if !(1..=MAX_CLIPS).contains(&count) {
        return Err(format!("Peça de 1 a {MAX_CLIPS} clipes."));
    }
    let prompt = prompt
        .map(|p| p.trim().chars().take(1800).collect::<String>())
        .filter(|p| !p.is_empty());
    let id_like = |text: &String| {
        !text.is_empty()
            && text.len() <= 40
            && text
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-')
    };
    let request = Request {
        count,
        prompt,
        scene: scene.filter(id_like),
        fix: fix.unwrap_or(false),
        hint: hint
            .map(|h| h.trim().chars().take(300).collect::<String>())
            .filter(|h| !h.is_empty()),
        recording: recording.filter(id_like),
        clip: clip.filter(id_like),
    };
    {
        let mut status = job.status.lock().map_err(|e| e.to_string())?;
        if status.state == "running" {
            return Err("Já existe uma geração automática em andamento.".into());
        }
        *status = Status {
            state: "running".into(),
            step: "studio".into(),
            path: Some(path.clone()),
            count,
            ..Status::default()
        };
    }
    job.cancel.store(false, Ordering::SeqCst);
    let thread_handle = handle.clone();
    std::thread::spawn(move || {
        let job = thread_handle.state::<Showcase>();
        let outcome = session(&thread_handle, &job, &path, &request);
        job.set(|s| match outcome {
            Ok(recording) => {
                s.state = "done".into();
                s.recording = Some(recording);
            }
            Err(_) if job.cancelled() => s.state = "cancelled".into(),
            Err(error) => {
                s.state = "failed".into();
                s.error = Some(error);
            }
        });
    });
    Ok(job.snapshot())
}

#[tauri::command]
pub fn showcase_status(job: State<'_, Showcase>) -> Status {
    job.snapshot()
}

#[tauri::command]
pub fn showcase_cancel(job: State<'_, Showcase>) -> Status {
    job.cancel.store(true, Ordering::SeqCst);
    job.snapshot()
}

/// Whether the game's scenes must be studied (again) before clips.
#[tauri::command]
pub fn showcase_study_check(handle: AppHandle, path: PathBuf) -> Result<StudyCheck, String> {
    let backend = handle.state::<Backend<SystemStore>>();
    let target = backend.showcase_target(&path).map_err(|e| e.message)?;
    Ok(study_check(&target.root))
}

/// After the agent's study: the scenes now match the code (false when the
/// agent did not leave a driver of scenes).
#[tauri::command]
pub fn showcase_studied(handle: AppHandle, path: PathBuf) -> Result<bool, String> {
    let backend = handle.state::<Backend<SystemStore>>();
    let target = backend.showcase_target(&path).map_err(|e| e.message)?;
    let driver = std::fs::read_to_string(target.root.join(OWN_DRIVER)).unwrap_or_default();
    if !is_scene_driver(&driver) {
        return Ok(false);
    }
    write_study(&target.root).map_err(|e| e.to_string())?;
    Ok(true)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn scene(id: &str, weight: f64) -> Scene {
        Scene {
            id: id.into(),
            title: id.into(),
            hook: String::new(),
            weight,
            seconds: 18.0,
            subject: String::new(),
            promise: String::new(),
        }
    }

    #[test]
    fn the_meta_answer_gives_the_scenes_within_bounds() {
        let meta = parse_meta(r#"{"version":2,"scenes":[{"id":"giant","title":"Gigante","hook":"Olha isso","weight":3,"seconds":40},{"id":"bad id!"},{"id":"shark","weight":-1}]}"#).unwrap();
        assert_eq!(meta.version, 2);
        assert_eq!(meta.scenes.len(), 2);
        assert_eq!(meta.scenes[0].seconds, 24.0);
        assert_eq!(meta.scenes[1].weight, 0.1);
        assert_eq!(meta.scenes[1].seconds, 18.0);
        let old = parse_meta(r#"{"version":1,"scenes":[]}"#).unwrap();
        assert_eq!(old.version, 1);
        assert!(old.scenes.is_empty());
        assert_eq!(
            parse_meta("error: the showcase driver must return a table with step()").unwrap_err(),
            "the showcase driver must return a table with step()"
        );
        assert!(parse_meta("nonsense").is_err());
    }

    #[test]
    fn runtimes_take_the_driver_and_stage_and_long_strings_cannot_be_closed() {
        let client = client_source("return { step = function() return \"done\" end }");
        assert!(client.contains("return { step = function() return \"done\" end }"));
        assert!(!client.contains("--PILOTBLOX_DRIVER--"));
        assert!(server_source("return {}").contains("(function(...)\n\treturn {}"));
        assert_eq!(long_string("a"), "[=[\na]=]");
        assert_eq!(long_string("x ]=] y"), "[==[\nx ]=] y]==]");
        let code = inject_code(CLIENT_PARENT, "LocalScript", "print(1)");
        assert!(code.contains("Instance.new(\"LocalScript\")"));
        assert!(code.contains("script.Source = [=[\nprint(1)]=]"));
        // The camera and movement helpers drivers use, and the take's measurements.
        for helper in [
            "PilotBlox.focus",
            "PilotBlox.player",
            "PilotBlox.glance",
            "PilotBlox.walkTo",
            "PilotBlox.place",
            "PilotBlox.subject",
            "\"metrics\"",
        ] {
            assert!(client.contains(helper), "{helper}");
        }
        // The ping never blocks the call: a runtime that never answers times out with a reason.
        assert!(code.contains("task.spawn(function()"));
        assert!(code.contains("still loading after 20 seconds"));
        // The runtimes answer before they load the driver or the stage, and report a load error.
        assert!(
            client.find("bridge.OnInvoke").unwrap() < client.find("pcall(function(...)").unwrap()
        );
        assert!(client.contains("failed to load"));
        let server = server_source("return {}");
        assert!(
            server.find("bridge.OnInvoke").unwrap() < server.find("pcall(function(...)").unwrap()
        );
    }

    #[test]
    fn problems_keep_the_reason_roblox_gives() {
        assert!(is_problem(
            "You must publish this place to the web to access DataStore."
        ));
        assert!(is_problem(
            "Requested module experienced an error while loading"
        ));
        assert!(is_problem(
            "Infinite yield possible on 'Workspace:WaitForChild(\"Map\")'"
        ));
        assert!(is_problem("[PilotBlox stage] cue: boom"));
        assert!(!is_problem("AUTOGAMING_CLIP 1 error | not a problem"));
        assert!(!is_problem("Bait Buddy loaded"));
    }

    #[test]
    fn bridge_calls_quote_their_arguments() {
        let code = bridge_code(Side::Server, "cue", Some("say \"hi\"\n"));
        assert!(code.contains("ServerScriptService"));
        assert!(code.contains(r#":Invoke("cue", "say \"hi\"\n")"#));
        assert!(bridge_code(Side::Client, "step", None).contains(":Invoke(\"step\")"));
    }

    #[test]
    fn key_actions_become_studio_keyboard_steps() {
        assert_eq!(key_actions("key:E").unwrap()[0]["key_code"], "E");
        let hold = key_actions("hold:F:99999").unwrap();
        assert_eq!(hold[1]["wait_time_ms"], 10_000);
        assert_eq!(hold[2]["action"], "keyUp");
        let both = key_actions("hold:W+A:500").unwrap();
        assert_eq!(both.as_array().unwrap().len(), 5);
        assert_eq!(both[1]["key_code"], "A");
        assert_eq!(both[4]["action"], "keyUp");
        let taps = key_actions("tap:Space:3").unwrap();
        assert_eq!(taps.as_array().unwrap().len(), 6);
        assert_eq!(
            key_actions("tap:Space:999")
                .unwrap()
                .as_array()
                .unwrap()
                .len(),
            40
        );
        assert!(key_actions("").is_none());
        assert!(key_actions("key:").is_none());
        assert!(key_actions("key:E;rm").is_none());
        assert!(key_actions("key:E+W").is_none());
        assert!(key_actions("click:E").is_none());
        assert!(key_actions("hold:E:soon").is_none());
        assert!(key_actions("hold:A+B+C+D+E:100").is_none());
        assert!(key_actions("stage:giant").is_none());
    }

    #[test]
    fn markers_are_read_from_the_output() {
        let output = "12:00:01 -- AUTOGAMING_CLIP 1796341229686 catch | Peguei um tubarão!\n\
noise\nAUTOGAMING_CLIP 1796341230000\nAUTOGAMING_CLIP soon catch\n";
        assert_eq!(
            markers(output),
            vec![
                (1796341229686, "catch | Peguei um tubarão!".to_owned()),
                (1796341230000, "moment".to_owned())
            ]
        );
    }

    #[test]
    fn a_take_whose_subject_leaves_the_screen_or_whose_avatar_gets_stuck_fails() {
        let payoff = vec![(12, "catch | Peguei!".to_owned())];
        let clean = Metrics {
            samples: 150,
            visible: 0.97,
            centered: 0.8,
            longest_hidden: 0.4,
            stuck: 0.2,
            ..Metrics::default()
        };
        assert!(metric_problems(&clean).is_empty());
        assert!(has_payoff(&payoff));
        let lost = Metrics {
            visible: 0.7,
            longest_hidden: 3.0,
            ..clean.clone()
        };
        assert!(metric_problems(&lost)[0].contains("fora da tela"));
        let aside = Metrics {
            centered: 0.3,
            ..clean.clone()
        };
        assert!(metric_problems(&aside)[0].contains("centro"));
        let stuck = Metrics {
            stuck: 2.5,
            ..clean.clone()
        };
        assert!(metric_problems(&stuck)[0].contains("sem sair do lugar"));
        // Too few samples to judge (a runtime that did not measure): no verdict.
        assert!(
            metric_problems(&Metrics {
                samples: 3,
                ..lost.clone()
            })
            .is_empty()
        );
        let parsed: Metrics = serde_json::from_str(
            r#"{"samples":40,"visible":0.5,"centered":0.5,"longestHidden":2.5,"stuck":0,"track":[[1000,0.5,0.4]],"gameUi":[[0.1,0.2,0.8,0.1]]}"#,
        )
        .unwrap();
        assert_eq!(parsed.longest_hidden, 2.5);
        assert_eq!(parsed.track, [[1000.0, 0.5, 0.4]]);
        assert_eq!(parsed.game_ui, [[0.1, 0.2, 0.8, 0.1]]);
        // A clean take beats a lost one of the same score.
        let take = |metrics: Metrics| Take {
            scene: scene("giant", 3.0),
            attempt: 1,
            capture: Capture {
                video: String::new(),
                started_ms: 0,
                seconds: 10.0,
            },
            markers: payoff.clone(),
            ended: "done".into(),
            actions: 1,
            metrics: Some(metrics),
            critique: Some(json!({ "score": 3 })),
        };
        // A take with clean measurements passes where a lost one fails, at the same score.
        let mut good = take(clean.clone());
        good.critique = Some(json!({ "score": 4 }));
        good.markers = vec![(4_000, "catch | Peguei!".to_owned())];
        assert!(
            showcase_bar::take_problems(&good).is_empty(),
            "{:?}",
            showcase_bar::take_problems(&good)
        );
        let mut bad = take(lost);
        bad.critique = Some(json!({ "score": 4 }));
        bad.markers = good.markers.clone();
        assert!(!showcase_bar::take_problems(&bad).is_empty());
    }

    #[test]
    fn a_capture_answer_gives_the_video_its_start_and_length() {
        let dir = std::env::temp_dir().join(format!("pilotblox-capture-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let manifest = dir.join("manifest.json");
        std::fs::write(
            &manifest,
            r#"{"creation_timestamp_ms":1796341229686,"video":{"duration_seconds":12.5}}"#,
        )
        .unwrap();
        let answer = json!({ "status": "completed", "artifacts": { "video": "C:\\v.mp4", "manifest": manifest } }).to_string();
        let capture = capture_result(&answer).unwrap();
        assert_eq!(
            capture,
            Capture {
                video: "C:\\v.mp4".into(),
                started_ms: 1796341229686,
                seconds: 12.5
            }
        );
        let seen: BTreeSet<(u64, String)> = [
            (1796341229000, "before".to_owned()),
            (1796341230000, "in".to_owned()),
            (1796341250000, "after".to_owned()),
        ]
        .into();
        assert_eq!(
            within(&seen, &capture),
            vec![(1796341230000, "in".to_owned())]
        );
        assert_eq!(capture_result("not json"), None);
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn the_study_follows_the_game_code() {
        let dir = tempfile::tempdir().unwrap();
        let root = dir.path();
        std::fs::create_dir_all(root.join("src/server")).unwrap();
        std::fs::write(root.join("src/server/Main.server.luau"), "print(1)\r\n").unwrap();
        assert_eq!(study_check(root).reason, "missing");
        std::fs::create_dir_all(root.join("pilotblox")).unwrap();
        std::fs::write(root.join(OWN_DRIVER), "return { step = function() end }").unwrap();
        assert_eq!(study_check(root).reason, "missing");
        std::fs::write(
            root.join(OWN_DRIVER),
            "local driver = { version = 2, scenes = {} }\nreturn driver",
        )
        .unwrap();
        // Written by hand, no study yet: taken as current and recorded.
        let check = study_check(root);
        assert!(!check.needs_study);
        assert!(root.join(STUDY_FILE).is_file());
        let before = src_hash(root);
        std::fs::write(root.join("src/server/Main.server.luau"), "print(1)\n").unwrap();
        assert_eq!(src_hash(root), before, "line endings do not count");
        std::fs::write(root.join("src/server/Main.server.luau"), "print(2)\n").unwrap();
        assert_eq!(study_check(root).reason, "changed");
        write_study(root).unwrap();
        assert_eq!(study_check(root).reason, "current");
    }

    #[test]
    fn the_creator_is_warned_of_missing_clips_and_of_a_thin_driver_only() {
        let meta = Meta {
            version: 2,
            scenes: ["a", "b", "c", "d"].map(|id| scene(id, 1.0)).to_vec(),
        };
        let report = |id: &str, state: &str| SceneReport {
            id: id.into(),
            title: id.into(),
            state: state.into(),
            takes: 1,
            fixes: 0,
            score: None,
            reason: String::new(),
        };
        let one = Request {
            count: 1,
            ..Request::default()
        };
        // One clip asked, one made, the other scenes not tried: nothing to say.
        assert_eq!(warning(&one, 1, &meta, &[report("a", "approved")]), None);
        // Two scenes failed: only two can still pass.
        let three = Request {
            count: 3,
            ..Request::default()
        };
        let failed = [
            report("a", "failed"),
            report("b", "failed"),
            report("c", "fixed"),
        ];
        let text = warning(&three, 2, &meta, &failed).unwrap();
        assert!(text.contains("Saíram 2 de 3 clipes"), "{text}");
        assert!(text.contains("só 2 cenas de 4"), "{text}");
        // A button on one scene never warns.
        let only = Request {
            scene: Some("a".into()),
            ..three
        };
        assert_eq!(warning(&only, 0, &meta, &failed), None);
    }

    #[test]
    fn the_fix_report_carries_the_take_the_scene_code_and_what_the_scene_lacks() {
        let take = Take {
            scene: scene("nebula", 3.0),
            attempt: 2,
            capture: Capture {
                video: String::new(),
                started_ms: 1_000,
                seconds: 7.3,
            },
            markers: vec![(3_500, "nebula | Abóbora NEBULOSA".into())],
            ended: "done".into(),
            actions: 1,
            metrics: Some(Metrics {
                samples: 70,
                visible: 0.99,
                centered: 0.96,
                track: vec![[1_000.0, 0.5, 0.65], [2_000.0, 0.35, 0.24]],
                game_ui: vec![[0.1, 0.2, 0.8, 0.1]],
                ..Metrics::default()
            }),
            critique: Some(
                json!({ "score": 3, "notes": "o avatar fica fora do quadro", "seen": "a abóbora azul fica rosa" }),
            ),
        };
        let problems = vec!["a tomada tem 7.3 s; precisa de pelo menos 8 s".to_owned()];
        let failure = Failure {
            take: Some(&take),
            problems: &problems,
            hint: Some("mais perto da abóbora"),
        };
        let driver = "local x = 1\nif id == \"nebula\" then\n\tPilotBlox.focus(tile)\nend\n";
        let report = failure_report(&take.scene, 1, &failure, driver, "");
        for part in [
            "Rodada 1 de 2. Pedido do criador: mais perto da abóbora.",
            "- a tomada tem 7.3 s",
            "não declara `subject` e `promise`",
            "2.5 s nebula | Abóbora NEBULOSA",
            "0 s (0.50, 0.65); 1 s (0.35, 0.24)",
            "a abóbora azul fica rosa",
            "PilotBlox.focus(tile)",
        ] {
            assert!(report.contains(part), "{part}\n{report}");
        }
        let declared = Scene {
            subject: "a abóbora".into(),
            promise: "fica rosa".into(),
            ..take.scene.clone()
        };
        assert!(!failure_report(&declared, 2, &failure, driver, "").contains("não declara"));
        let task = fix_task(&take.scene, 1, "pilotblox/fix/nebula.md");
        assert!(task.starts_with("Consertar cena:"));
        assert!(task.contains("pilotblox/fix/nebula.md") && task.contains("\"passes\": true"));
    }

    #[test]
    fn takes_go_to_the_clips_service_with_their_scene_and_critique() {
        let take = Take {
            scene: Scene {
                hook: "Olha o tamanho".into(),
                ..scene("giant", 3.0)
            },
            attempt: 2,
            capture: Capture {
                video: "C:\\a.mp4".into(),
                started_ms: 100,
                seconds: 14.0,
            },
            markers: vec![(2_100, "catch | 40 kg".into())],
            ended: "done".into(),
            actions: 12,
            metrics: None,
            critique: Some(json!({ "score": 4, "notes": "close", "framing": "full" })),
        };
        let target = Target {
            root: PathBuf::from("C:\\games\\bait"),
            place_id: None,
            has_ids: true,
            name: "Bait Buddy".into(),
            description: "fish".into(),
        };
        let request = Request {
            count: 1,
            ..Request::default()
        };
        let failed = SceneReport {
            id: "shark".into(),
            title: "Shark".into(),
            state: "failed".into(),
            takes: 3,
            fixes: 2,
            score: Some(2.0),
            reason: "o tubarão some da tela".into(),
        };
        let body = takes_body(&target, &request, &[take], &[failed]);
        assert_eq!(body["path"], "C:\\games\\bait");
        assert_eq!(body["scenes"][0]["state"], "failed");
        assert!(body.get("replace").is_none() || body["replace"].is_null());
        assert_eq!(body["segments"][0]["scene"]["hook"], "Olha o tamanho");
        assert_eq!(body["segments"][0]["score"], 4);
        assert_eq!(body["segments"][0]["take"], 2);
        assert_eq!(body["segments"][0]["framing"], "full");
        assert_eq!(body["markers"][0]["label"], "catch | 40 kg");
    }

    fn var(name: &str) -> String {
        std::env::var(name).unwrap_or_else(|_| panic!("{name}"))
    }

    /// The game page name and description, as `Backend::showcase_target` reads them.
    fn page(root: &Path) -> (String, String) {
        let page: Value = std::fs::read_to_string(root.join("page.json"))
            .ok()
            .and_then(|text| serde_json::from_str(&text).ok())
            .unwrap_or_default();
        let name = page["name"].as_str().unwrap_or("game");
        let name = name.split(':').next().unwrap_or(name).trim().to_owned();
        let description = page["description"]
            .as_str()
            .unwrap_or_default()
            .chars()
            .take(1200)
            .collect();
        (name, description)
    }

    /// The clips mission's measurement (devloop/prompts/clips-accuracy.md): one
    /// generation through the app's own recording code, in the Studio window
    /// PILOTBLOX_TEST_STUDIO (with the game PILOTBLOX_BENCH_GAME open), handed to
    /// a clips worker on PILOTBLOX_CLIPS_PORT with key PILOTBLOX_CLIPS_KEY.
    /// Fixes for the bench: Claude Code on this computer with the study skill as
    /// its system prompt, files of the game folder and, for takes, this same test
    /// binary (`bench_take`), which runs the app's own take code.
    struct BenchAgent {
        root: PathBuf,
        runs: Mutex<Vec<(String, std::process::Child, PathBuf)>>,
    }

    impl Agent for BenchAgent {
        fn start(&self, task: &str) -> Result<String, String> {
            let program = crate::own_claude::find_claude().ok_or("no claude")?;
            let skill =
                Path::new(env!("CARGO_MANIFEST_DIR")).join("../../server/skills/showcase-study.md");
            let skill = std::fs::read_to_string(skill).map_err(|e| e.to_string())?;
            let exe = std::env::current_exe().map_err(|e| e.to_string())?;
            let system = format!(
                "{skill}\n\n## Neste ambiente\n\nVocê trabalha na pasta do jogo (diretório atual). A ferramenta showcase_take aqui é um comando: `PILOTBLOX_BENCH_SCENE=<id da cena> \"{}\" showcase::tests::bench_take --ignored --exact --nocapture` pelo Bash (leva 1 a 2 minutos); a resposta é o JSON na linha que começa com BENCH_TAKE. Mude só arquivos em pilotblox/.",
                exe.display().to_string().replace('\\', "/")
            );
            let n = self.runs.lock().unwrap().len();
            let dir =
                std::env::temp_dir().join(format!("pilotblox-bench-{}-{n}", std::process::id()));
            std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
            std::fs::write(dir.join("system.md"), system).map_err(|e| e.to_string())?;
            let out = dir.join("out.txt");
            let child = std::process::Command::new(program)
                .current_dir(&self.root)
                .args([
                    "-p",
                    task,
                    "--output-format",
                    "text",
                    "--allowedTools",
                    "Read,Edit,Write,Bash,Glob,Grep",
                    "--setting-sources",
                    "",
                    "--no-session-persistence",
                    "--max-turns",
                    "80",
                    "--system-prompt-file",
                ])
                .arg(dir.join("system.md"))
                .stdout(std::fs::File::create(&out).map_err(|e| e.to_string())?)
                .stderr(std::fs::File::create(dir.join("err.txt")).map_err(|e| e.to_string())?)
                .spawn()
                .map_err(|e| e.to_string())?;
            println!("BENCH fix agent started: {}", dir.display());
            let id = format!("bench-{n}");
            self.runs.lock().unwrap().push((id.clone(), child, out));
            Ok(id)
        }

        fn poll(&self, id: &str) -> Result<Option<String>, String> {
            let mut runs = self.runs.lock().unwrap();
            let Some((_, child, out)) = runs.iter_mut().find(|(run, _, _)| run == id) else {
                return Err("no run".into());
            };
            match child.try_wait().map_err(|e| e.to_string())? {
                None => Ok(None),
                Some(status) => {
                    let text = std::fs::read_to_string(out).unwrap_or_default();
                    println!("BENCH fix agent {id} ended {status}: {}", tail(&text, 600));
                    if status.success() {
                        Ok(Some(text))
                    } else {
                        Err(format!("claude saiu com {status}"))
                    }
                }
            }
        }

        fn stop(&self, id: &str) {
            if let Some((_, child, _)) = self
                .runs
                .lock()
                .unwrap()
                .iter_mut()
                .find(|(run, _, _)| run == id)
            {
                let _ = child.kill();
            }
        }
    }

    /// One take for the bench's fix agent (see [`BenchAgent`]).
    #[test]
    #[ignore = "called by the bench's fix agent"]
    fn bench_take() {
        let id = var("PILOTBLOX_TEST_STUDIO");
        let root = PathBuf::from(var("PILOTBLOX_BENCH_GAME"));
        let scene = std::env::var("PILOTBLOX_BENCH_SCENE").unwrap_or_default();
        match take_in(&id, &root, &scene) {
            Ok(answer) => println!("BENCH_TAKE {answer}"),
            Err(error) => println!("BENCH_TAKE {}", json!({ "error": error })),
        }
    }

    /// A whole automatic generation, as the app runs it, against a clips worker
    /// (`PILOTBLOX_CLIPS_PORT`): `PILOTBLOX_BENCH_COUNT` clips of the game in
    /// `PILOTBLOX_BENCH_GAME`, open in Studio `PILOTBLOX_TEST_STUDIO`.
    /// `PILOTBLOX_BENCH_FIX=1` lets Claude Code fix failing scenes;
    /// `PILOTBLOX_BENCH_SCENE` records only that scene (with a fix first when
    /// `PILOTBLOX_BENCH_FIX_FIRST=1`).
    #[test]
    #[ignore = "needs Roblox Studio, a clips worker and the bench variables"]
    fn bench_generation() {
        let id = var("PILOTBLOX_TEST_STUDIO");
        let root = PathBuf::from(var("PILOTBLOX_BENCH_GAME"));
        let count: u32 = var("PILOTBLOX_BENCH_COUNT").parse().unwrap();
        let key = var("PILOTBLOX_CLIPS_KEY");
        let started = Instant::now();
        let (name, description) = page(&root);
        let target = Target {
            root: root.clone(),
            place_id: None,
            has_ids: true,
            name,
            description,
        };
        let job = Showcase::default();
        let agent = BenchAgent {
            root: root.clone(),
            runs: Mutex::new(Vec::new()),
        };
        let fixes = std::env::var("PILOTBLOX_BENCH_FIX").is_ok_and(|v| v == "1");
        let request = Request {
            count,
            scene: std::env::var("PILOTBLOX_BENCH_SCENE")
                .ok()
                .filter(|s| !s.is_empty()),
            fix: std::env::var("PILOTBLOX_BENCH_FIX_FIRST").is_ok_and(|v| v == "1"),
            ..Request::default()
        };
        let result = generate(
            &id,
            &job,
            &key,
            &target,
            &request,
            fixes.then_some(&agent as &dyn Agent),
        );
        let status = job.snapshot();
        for scene in &status.scenes {
            println!("BENCH scene {}", serde_json::to_string(scene).unwrap());
        }
        println!(
            "BENCH {}",
            json!({ "recording": result.as_ref().ok(), "error": result.as_ref().err(), "seconds": started.elapsed().as_secs(), "approved": status.approved, "warning": status.warning })
        );
    }

    /// The Rust path end to end in a real Studio: `PILOTBLOX_TEST_STUDIO` is the
    /// id of a Studio window (from Studio's MCP) with Bait Buddy open.
    #[test]
    #[ignore = "needs Roblox Studio open with Bait Buddy (PILOTBLOX_TEST_STUDIO)"]
    fn a_real_take_in_studio() {
        let id = std::env::var("PILOTBLOX_TEST_STUDIO").expect("PILOTBLOX_TEST_STUDIO");
        let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../../games/06-bait-buddy");
        let listed = take_in(&id, &root, "").unwrap();
        assert!(listed["scenes"].as_array().unwrap().len() >= 5, "{listed}");
        let take = take_in(&id, &root, "shark").unwrap();
        println!("{take:#}");
        assert_eq!(take["payoff"], true, "{take}");
        assert_eq!(take["ended"], "done", "{take}");
    }
}
