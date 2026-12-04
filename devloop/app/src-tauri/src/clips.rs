use std::fs::{self, OpenOptions};
use std::io::{Read, Write};
use std::net::{SocketAddr, TcpStream};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::Mutex;
use std::time::{Duration, Instant};
use tauri::{AppHandle, Manager, State, Url};

use pilotblox_roblox::{SecretStore, SystemStore};
use ring::rand::{SecureRandom, SystemRandom};
use zeroize::Zeroizing;

const ORIGIN: &str = "http://127.0.0.1:4311";
const WORKER_ENTRY: &str = "worker.mjs";
const TIKTOK_VAULT_ENTRY: &str = "tiktok-settings-encryption";

#[derive(Default)]
pub struct ClipsService(Mutex<Option<Worker>>);

struct Worker {
    process: Child,
    key: String,
}

#[derive(serde::Serialize)]
pub struct ClipConnection {
    origin: &'static str,
    key: String,
    directory: PathBuf,
}

impl ClipsService {
    pub fn stop(&self) {
        if let Ok(mut child) = self.0.lock()
            && let Some(mut worker) = child.take()
        {
            let _ = worker.process.kill();
            let _ = worker.process.wait();
        }
    }
}

fn ready(key: &str) -> bool {
    let address = SocketAddr::from(([127, 0, 0, 1], 4311));
    let timeout = Duration::from_millis(250);
    let Ok(mut stream) = TcpStream::connect_timeout(&address, timeout) else {
        return false;
    };
    let _ = stream.set_read_timeout(Some(timeout));
    let _ = stream.set_write_timeout(Some(timeout));
    if write!(stream, "GET /api/health HTTP/1.0\r\nHost: 127.0.0.1:4311\r\nX-PilotBlox-Clips: {key}\r\nConnection: close\r\n\r\n").is_err() {
        return false;
    }
    let mut response = String::new();
    stream.read_to_string(&mut response).is_ok()
        && response.starts_with("HTTP/1.1 200 ")
        && response.ends_with("pilotblox-clips")
}

fn codex_program() -> Option<PathBuf> {
    let path = crate::own_codex::find_codex()?;
    if path
        .extension()
        .is_some_and(|ext| ext.eq_ignore_ascii_case("cmd"))
    {
        let entry = path
            .parent()?
            .join("node_modules/@openai/codex/bin/codex.js");
        return entry.is_file().then_some(entry);
    }
    Some(path)
}

fn tiktok_settings_key() -> Option<Zeroizing<String>> {
    let vault = SystemStore::new();
    if let Some(key) = vault.get(TIKTOK_VAULT_ENTRY).ok()? {
        return Some(key);
    }
    let mut bytes = Zeroizing::new([0u8; 32]);
    SystemRandom::new().fill(bytes.as_mut()).ok()?;
    let key = Zeroizing::new(
        bytes
            .iter()
            .map(|byte| format!("{byte:02x}"))
            .collect::<String>(),
    );
    vault.set(TIKTOK_VAULT_ENTRY, &key).ok()?;
    Some(key)
}

/// Drops the verbatim prefix (\\?\) Windows resource paths can carry, which
/// some programs started by the worker do not accept.
fn plain_path(path: &Path) -> PathBuf {
    let text = path.to_string_lossy();
    match text.strip_prefix(r"\\?\") {
        Some(rest) if !rest.starts_with("UNC\\") => PathBuf::from(rest),
        _ => path.to_path_buf(),
    }
}

fn start(handle: &AppHandle, directory: &Path, service: &ClipsService) -> Result<String, String> {
    let root = handle
        .path()
        .resource_dir()
        .map_err(|error| error.to_string())?
        .join("clips-runtime");
    let worker = root.join(WORKER_ENTRY);
    let node = root.join("node.exe");
    if !worker.is_file() || !node.is_file() {
        return Err(
            "Os arquivos de clipes estão ausentes. Reinstale a versão Windows do PilotBlox.".into(),
        );
    }
    let mut slot = service.0.lock().map_err(|error| error.to_string())?;
    if let Some(worker) = slot.as_ref()
        && ready(&worker.key)
    {
        return Ok(worker.key.clone());
    }
    if let Some(mut worker) = slot.take() {
        let _ = worker.process.kill();
        let _ = worker.process.wait();
    }
    fs::create_dir_all(directory).map_err(|error| error.to_string())?;
    let log = OpenOptions::new()
        .create(true)
        .append(true)
        .open(directory.join("worker.log"))
        .map_err(|error| error.to_string())?;
    let mut bytes = [0u8; 32];
    SystemRandom::new()
        .fill(&mut bytes)
        .map_err(|_| "Falha ao criar a sessão local.")?;
    let key = bytes
        .iter()
        .map(|byte| format!("{byte:02x}"))
        .collect::<String>();
    let mut command = Command::new(node);
    // The Windows resource directory can use a verbatim path (\\?\), which
    // Node's entry-point resolver rejects: the script goes as a plain path. The
    // worker runs in the data directory, where Remotion keeps the browser it
    // downloads for the first pro edit (in the install directory each update
    // would throw it away).
    command
        .arg(plain_path(&worker))
        .current_dir(directory)
        .env("CLIPS_DATA_DIR", directory)
        .env("PILOTBLOX_CLIPS_KEY", &key)
        // Keep the write end in Child. Windows closes it even if the updater
        // terminates the app before Tauri can run its shutdown handler.
        .env("PILOTBLOX_WORKER_LIFETIME", "stdin")
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(log);
    command.env_remove("TIKTOK_SETTINGS_KEY");
    if let Some(settings_key) = tiktok_settings_key() {
        command.env("TIKTOK_SETTINGS_KEY", settings_key.as_str());
    }
    if let Some(codex) = codex_program() {
        command.env("PILOTBLOX_CODEX_BIN", codex);
    }
    // The prebuilt Remotion composition of the pro edit.
    let studio = root.join("clip-studio");
    if studio.join("index.html").is_file() {
        command.env("PILOTBLOX_REMOTION_BUNDLE", plain_path(&studio));
    }
    // The bundled LGPL FFmpeg; without it the worker falls back to one on PATH.
    for (variable, file) in [("FFMPEG_BIN", "ffmpeg.exe"), ("FFPROBE_BIN", "ffprobe.exe")] {
        let program = root.join("ffmpeg").join(file);
        if program.is_file() {
            command.env(variable, plain_path(&program));
        }
    }
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        command.creation_flags(0x0800_0000);
    }
    let mut process = command
        .spawn()
        .map_err(|error| format!("Não foi possível iniciar o serviço de clipes: {error}"))?;
    let deadline = Instant::now() + Duration::from_secs(8);
    while Instant::now() < deadline {
        if let Some(status) = process.try_wait().map_err(|error| error.to_string())? {
            if status.code() == Some(42) {
                return Err("A porta 4311 já está em uso. Feche o serviço anterior de clipes e tente novamente.".into());
            }
            return Err(format!(
                "O serviço de clipes encerrou ao iniciar. Confira a porta 4311 e o log em {}.",
                directory.display()
            ));
        }
        if ready(&key) {
            *slot = Some(Worker {
                process,
                key: key.clone(),
            });
            return Ok(key);
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    let _ = process.kill();
    let _ = process.wait();
    Err("O serviço local de clipes não respondeu.".into())
}

pub fn resume(handle: AppHandle) {
    let Ok(directory) = handle.path().app_data_dir().map(|path| path.join("clips")) else {
        return;
    };
    if directory.join("recordings.json").is_file() {
        std::thread::spawn(move || {
            let _ = start(&handle, &directory, &handle.state::<ClipsService>());
        });
    }
}

/// Starts the clips service if needed and returns its key (for the automatic Studio session).
pub fn ensure(handle: &AppHandle) -> Result<String, String> {
    let directory = handle
        .path()
        .app_data_dir()
        .map_err(|error| error.to_string())?
        .join("clips");
    let service = handle.state::<ClipsService>();
    start(handle, &directory, &service)
}

/// The clips service port: 4311, or `PILOTBLOX_CLIPS_PORT` for a second worker in
/// development (the same variable the worker reads).
fn service_port() -> u16 {
    std::env::var("PILOTBLOX_CLIPS_PORT")
        .ok()
        .and_then(|p| p.parse().ok())
        .unwrap_or(4311)
}

/// POSTs JSON to the local clips service and returns the answer's body.
/// Plain HTTP/1.0 over loopback, like the health check.
pub fn post_json(
    key: &str,
    path: &str,
    body: &serde_json::Value,
) -> Result<serde_json::Value, String> {
    let port = service_port();
    let address = SocketAddr::from(([127, 0, 0, 1], port));
    let mut stream = TcpStream::connect_timeout(&address, Duration::from_secs(2))
        .map_err(|error| format!("O serviço de clipes não respondeu: {error}"))?;
    // Joining long captures can take a while.
    let _ = stream.set_read_timeout(Some(Duration::from_secs(300)));
    let _ = stream.set_write_timeout(Some(Duration::from_secs(10)));
    let text = body.to_string();
    write!(
        stream,
        "POST {path} HTTP/1.0\r\nHost: 127.0.0.1:{port}\r\nX-PilotBlox-Clips: {key}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{text}",
        text.len()
    )
    .map_err(|error| error.to_string())?;
    let mut response = String::new();
    stream
        .read_to_string(&mut response)
        .map_err(|error| error.to_string())?;
    let (head, body) = response.split_once("\r\n\r\n").unwrap_or((&response, ""));
    let value: serde_json::Value = serde_json::from_str(body).unwrap_or(serde_json::Value::Null);
    let ok = head.starts_with("HTTP/1.1 2") || head.starts_with("HTTP/1.0 2");
    if ok {
        Ok(value)
    } else {
        Err(value
            .get("error")
            .and_then(serde_json::Value::as_str)
            .unwrap_or("O serviço de clipes recusou a gravação.")
            .to_owned())
    }
}

#[tauri::command]
pub async fn start_clips(
    handle: AppHandle,
    service: State<'_, ClipsService>,
) -> Result<ClipConnection, String> {
    let directory = handle
        .path()
        .app_data_dir()
        .map_err(|error| error.to_string())?
        .join("clips");
    let key = start(&handle, &directory, &service)?;
    Ok(ClipConnection {
        origin: ORIGIN,
        key,
        directory,
    })
}

#[tauri::command]
pub fn open_clips_link(url: String) -> Result<(), String> {
    let parsed = Url::parse(&url).map_err(|_| "Endereço inválido.")?;
    let tiktok = parsed.scheme() == "https"
        && parsed.host_str() == Some("www.tiktok.com")
        && parsed.port().is_none()
        && matches!(
            parsed.path(),
            "/v2/auth/authorize/" | "/tiktokstudio/upload"
        );
    if !tiktok {
        return Err("Endereço do TikTok inválido.".into());
    }
    crate::backend::spawn_browser(parsed.as_str()).map_err(|error| error.message)
}
