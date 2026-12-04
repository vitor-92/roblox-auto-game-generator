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
    }
    Ok(meta)
}

/// The scenes to record for `count` clips: every scene once first (heaviest
/// first, so the same scene never repeats while others are left), then more
/// takes of the heavier ones, each in proportion to its weight.
pub fn plan(scenes: &[Scene], count: u32) -> Vec<Scene> {
    let mut order: Vec<&Scene> = scenes.iter().collect();
    order.sort_by(|a, b| b.weight.total_cmp(&a.weight));
    let mut times = vec![0u32; order.len()];
    let mut picked: Vec<Scene> = Vec::new();
    for (index, scene) in order.iter().enumerate().take(count as usize) {
        times[index] = 1;
        picked.push((*scene).clone());
    }
    while picked.len() < count as usize && !order.is_empty() {
        let score = |i: usize| order[i].weight / f64::from(1 + times[i]);
        // Ties go to the earlier (heavier) scene.
        let best = (0..order.len())
            .max_by(|&a, &b| score(a).total_cmp(&score(b)).then(b.cmp(&a)))
            .unwrap_or(0);
        times[best] += 1;
        picked.push(order[best].clone());
    }
    picked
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

/// Whether to record a scene again: no payoff, or the critique asked for it,
/// while retakes are left.
pub fn retake(
    markers: &[(u64, String)],
    metrics: Option<&Metrics>,
    critique: Option<&Value>,
    attempt: u32,
) -> bool {
    let rejected = critique
        .and_then(|c| c.get("retake"))
        .and_then(Value::as_bool)
        .unwrap_or(false);
    let measured = metrics.is_some_and(|m| !metric_problems(m).is_empty());
    attempt <= MAX_RETAKES && (!has_payoff(markers) || measured || rejected)
}

fn score_of(take: &Take) -> f64 {
    let critique = take
        .critique
        .as_ref()
        .and_then(|c| c.get("score"))
        .and_then(Value::as_f64)
        .unwrap_or(3.0);
    let clean = take
        .metrics
        .as_ref()
        .is_none_or(|m| metric_problems(m).is_empty());
    critique + if has_payoff(&take.markers) { 10.0 } else { 0.0 } + if clean { 5.0 } else { 0.0 }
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
            "metrics": take.metrics,
        }),
    )
    .ok()
}

fn remove_capture(take: &Take) {
    if let Some(folder) = Path::new(&take.capture.video).parent() {
        let _ = std::fs::remove_dir_all(folder);
    }
}

/// Records the planned scenes, each until a take passes (or its retakes run
/// out); keeps the best take of each.
fn record_scenes(
    id: &str,
    job: &Showcase,
    key: &str,
    planned: &[Scene],
) -> Result<Vec<Take>, String> {
    let mut kept = Vec::new();
    let mut failed = Vec::new();
    for (index, scene) in planned.iter().enumerate() {
        let mut best: Option<Take> = None;
        for attempt in 1..=1 + MAX_RETAKES {
            if job.cancelled() {
                break;
            }
            job.set(|s| {
                s.step = "recording".into();
                s.scene = Some(scene.id.clone());
                s.take = attempt;
                s.segment = index as u32 + 1;
            });
            // A scene that cannot start is skipped; the others still record.
            let mut take = match record_take(id, scene, attempt, &|| job.cancelled()) {
                Ok(take) => take,
                Err(_) if job.cancelled() => break,
                Err(reason) => {
                    failed.push(format!("{}: {reason}", scene.id));
                    break;
                }
            };
            take.critique = critique(key, &take);
            let again = retake(
                &take.markers,
                take.metrics.as_ref(),
                take.critique.as_ref(),
                attempt,
            );
            match &best {
                Some(previous) if score_of(previous) >= score_of(&take) => remove_capture(&take),
                _ => {
                    if let Some(previous) = best.replace(take) {
                        remove_capture(&previous);
                    }
                }
            }
            if !again {
                break;
            }
        }
        // Only a take whose moment happened reaches the clips.
        match best {
            Some(take) if has_payoff(&take.markers) => kept.push(take),
            Some(take) => remove_capture(&take),
            None => {}
        }
    }
    if kept.is_empty() && !failed.is_empty() && !job.cancelled() {
        return Err(format!(
            "Nenhuma cena pôde ser gravada. {}",
            failed.join("; ")
        ));
    }
    Ok(kept)
}

/// The import body for the clips service: one segment per take, with its scene.
pub fn takes_body(
    target_name: &str,
    description: &str,
    count: u32,
    prompt: &str,
    takes: &[Take],
) -> Value {
    json!({
        "gameName": target_name,
        "description": description,
        "count": count,
        "prompt": prompt,
        "segments": takes.iter().map(|take| json!({
            "path": take.capture.video,
            "startedMs": take.capture.started_ms,
            "scene": { "id": take.scene.id, "title": take.scene.title, "hook": take.scene.hook, "seconds": take.scene.seconds },
            "take": take.attempt,
            "score": take.critique.as_ref().and_then(|c| c.get("score")).cloned(),
            "notes": take.critique.as_ref().and_then(|c| c.get("notes")).cloned(),
            "framing": take.critique.as_ref().and_then(|c| c.get("framing")).cloned(),
        })).collect::<Vec<_>>(),
        "markers": takes.iter().flat_map(|take| take.markers.iter().map(|(ms, label)| json!({ "ms": ms, "label": label }))).collect::<Vec<_>>(),
    })
}

fn session(
    handle: &AppHandle,
    job: &Showcase,
    path: &Path,
    count: u32,
    prompt: Option<String>,
) -> Result<String, String> {
    let backend = handle.state::<Backend<SystemStore>>();
    let target = backend.showcase_target(path).map_err(|e| e.message)?;
    // Every scene is planned for its game: no scenes, no recording.
    let driver = std::fs::read_to_string(target.root.join(OWN_DRIVER))
        .ok()
        .filter(|text| is_scene_driver(text))
        .ok_or_else(|| {
            "Este jogo ainda não tem cenas. O PilotBlox precisa estudar o jogo antes de gravar: entre na sua conta e clique em Gerar de novo.".to_owned()
        })?;
    let stage = std::fs::read_to_string(target.root.join(OWN_STAGE)).unwrap_or_default();
    job.set(|s| {
        s.game = Some(target.name.clone());
        s.step = "studio".into();
    });
    let key = crate::clips::ensure(handle)?;
    let id = studio_for(handle, &target, path, job)?;
    job.set(|s| s.step = "loading".into());
    let meta = start_test(&id, &target.root, &driver, &stage, &|| job.cancelled());
    let meta = match meta {
        Ok(meta) => meta,
        Err(error) => {
            end_test(&id);
            return Err(error);
        }
    };
    let prompt = prompt.unwrap_or_default();
    if meta.version < 2 || meta.scenes.is_empty() {
        end_test(&id);
        return Err(
            "O roteiro deste jogo não lista cenas. Clique em Estudar o jogo de novo.".into(),
        );
    }
    let planned = plan(&meta.scenes, count);
    job.set(|s| s.segments = planned.len() as u32);
    let takes = record_scenes(&id, job, &key, &planned);
    end_test(&id);
    let takes = takes?;
    if job.cancelled() {
        return Err("cancelled".into());
    }
    if takes.is_empty() {
        return Err(
            "Nenhuma cena chegou ao seu momento. Peça ao agente para estudar o jogo de novo."
                .into(),
        );
    }
    let body = takes_body(&target.name, &target.description, count, &prompt, &takes);
    job.set(|s| s.step = "importing".into());
    let recording = crate::clips::post_json(&key, "/api/clips/studio", &body)?;
    Ok(recording
        .get("id")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_owned())
}

/// The agent's `showcase_take` (while it studies a game): a fresh play test
/// with the project's driver and stage, one take of `scene` (none: only the
/// scene list), the markers that fired, the critique, then the test stops.
pub fn agent_take(root: &Path, place_id: Option<u64>, scene: &str) -> Result<Value, String> {
    if !cfg!(windows) {
        return Err("showcase takes need Roblox Studio on Windows".into());
    }
    let id = studio::chosen(place_id).map_err(|e| e.message)?;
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
        .and_then(|handle| crate::clips::ensure(handle).ok());
    take.critique = key.as_deref().and_then(|key| critique(key, &take));
    remove_capture(&take);
    let problems: Vec<&str> = output.lines().filter(|l| is_problem(l)).take(30).collect();
    Ok(json!({
        "scenes": scenes,
        "scene": chosen.id,
        "ended": take.ended,
        "seconds": take.capture.seconds,
        "actions": take.actions,
        "markers": take.markers.iter().map(|(ms, label)| json!({ "at": format!("{:.1}s", (*ms as f64 - take.capture.started_ms as f64) / 1000.0), "label": label })).collect::<Vec<_>>(),
        "payoff": has_payoff(&take.markers),
        "metrics": take.metrics,
        "metricProblems": take.metrics.as_ref().map(metric_problems).unwrap_or_default(),
        "critique": take.critique,
        "problems": problems,
    }))
}

fn tail(text: &str, chars: usize) -> String {
    let count = text.chars().count();
    text.chars().skip(count.saturating_sub(chars)).collect()
}

#[tauri::command]
pub fn showcase_start(
    handle: AppHandle,
    job: State<'_, Showcase>,
    path: PathBuf,
    count: u32,
    prompt: Option<String>,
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
        let outcome = session(&thread_handle, &job, &path, count, prompt);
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
    fn the_plan_covers_every_scene_before_repeating_by_weight() {
        let scenes = [
            scene("snap", 1.0),
            scene("giant", 3.0),
            scene("shiny", 2.0),
            scene("shark", 2.0),
            scene("swallowed", 2.0),
        ];
        let ids = |count| {
            plan(&scenes, count)
                .into_iter()
                .map(|s| s.id)
                .collect::<Vec<_>>()
        };
        assert_eq!(ids(3), ["giant", "shiny", "shark"]);
        assert_eq!(ids(5), ["giant", "shiny", "shark", "swallowed", "snap"]);
        // More clips than scenes: the heavy one again, every scene at least once.
        let eight = ids(8);
        assert_eq!(eight.len(), 8);
        for s in &scenes {
            assert!(eight.contains(&s.id));
        }
        assert_eq!(eight.iter().filter(|id| *id == "giant").count(), 3);
        assert!(plan(&[], 3).is_empty());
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
    fn a_take_is_recorded_again_without_its_payoff_or_when_rejected() {
        let grab = vec![(10, "grab".to_owned())];
        let payoff = vec![(10, "grab".to_owned()), (12, "catch | Peguei!".to_owned())];
        assert!(retake(&grab, None, None, 1));
        assert!(retake(&grab, None, None, MAX_RETAKES));
        assert!(!retake(&grab, None, None, MAX_RETAKES + 1));
        assert!(!retake(&payoff, None, None, 1));
        assert!(!retake(
            &payoff,
            None,
            Some(&json!({ "score": 4, "retake": false })),
            1
        ));
        assert!(retake(
            &payoff,
            None,
            Some(&json!({ "score": 2, "retake": true })),
            2
        ));
        assert!(!retake(
            &payoff,
            None,
            Some(&json!({ "retake": true })),
            MAX_RETAKES + 1
        ));
        assert!(has_payoff(&payoff));
        assert!(!has_payoff(&grab));
    }

    #[test]
    fn a_take_whose_subject_leaves_the_screen_or_whose_avatar_gets_stuck_is_recorded_again() {
        let payoff = vec![(12, "catch | Peguei!".to_owned())];
        let clean = Metrics {
            samples: 150,
            visible: 0.97,
            centered: 0.8,
            longest_hidden: 0.4,
            stuck: 0.2,
        };
        assert!(metric_problems(&clean).is_empty());
        assert!(!retake(&payoff, Some(&clean), None, 1));
        let lost = Metrics {
            visible: 0.7,
            longest_hidden: 3.0,
            ..clean.clone()
        };
        assert!(metric_problems(&lost)[0].contains("fora da tela"));
        assert!(retake(&payoff, Some(&lost), None, 1));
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
        assert!(retake(&payoff, Some(&stuck), None, 1));
        // Too few samples to judge (a runtime that did not measure): no verdict.
        assert!(
            metric_problems(&Metrics {
                samples: 3,
                ..lost.clone()
            })
            .is_empty()
        );
        let parsed: Metrics = serde_json::from_str(
            r#"{"samples":40,"visible":0.5,"centered":0.5,"longestHidden":2.5,"stuck":0}"#,
        )
        .unwrap();
        assert_eq!(parsed.longest_hidden, 2.5);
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
        assert!(score_of(&take(clean.clone())) > score_of(&take(lost)));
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
        let body = takes_body("Bait Buddy", "fish", 1, "", &[take]);
        assert_eq!(body["segments"][0]["scene"]["hook"], "Olha o tamanho");
        assert_eq!(body["segments"][0]["score"], 4);
        assert_eq!(body["segments"][0]["take"], 2);
        assert_eq!(body["segments"][0]["framing"], "full");
        assert_eq!(body["markers"][0]["label"], "catch | 40 kg");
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
