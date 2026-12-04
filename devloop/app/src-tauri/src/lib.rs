mod account;
mod approvals;
mod backend;
mod clips;
mod experience;
mod github;
mod launch;
mod license;
mod own_claude;
mod own_codex;
mod own_ideas;
mod own_mcp;
mod roblox_login;
mod showcase;
mod showcase_bar;
mod studio;
mod studio_sync;
mod supervisor;
mod tools;

use std::path::PathBuf;

use backend::{Backend, CommandError, KeyStatus, ProjectRow, SpendLimits};
use pilotblox_core::CoreInfo;
use pilotblox_projects::remote::{RemoteStatus, SyncReport};
use pilotblox_projects::{
    CommitDiff, CommitSummary, FileChange, FileList, FileText, ProjectInfo, ProjectSettings,
    WorkingChange,
};
use pilotblox_roblox::{KeyReport, Published, SystemStore, UreqTransport};
use pilotblox_toolchain::checks::StepReport;
use std::sync::atomic::AtomicBool;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use supervisor::{BridgeState, Link, SharedState};
use tauri::menu::{Menu, MenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Manager, State, WindowEvent};

type App<'a> = State<'a, Backend<SystemStore>>;
type Answer<T> = Result<T, CommandError>;

/// A newer version on the update feed.
#[derive(serde::Serialize)]
#[serde(rename_all = "camelCase")]
struct UpdateInfo {
    version: String,
    notes: Option<String>,
    /// The feed says this app may not go on without updating.
    mandatory: bool,
    /// The version running now.
    current: String,
}

/// Download progress of an update, sent to the interface as `update-progress`.
#[derive(Clone, serde::Serialize)]
#[serde(rename_all = "camelCase")]
struct UpdateProgress {
    downloaded: u64,
    total: Option<u64>,
}

fn update_error(error: tauri_plugin_updater::Error) -> CommandError {
    CommandError::owned("update_failed".to_owned(), error.to_string())
}

/// Asks the update feed for a newer signed version (none in development builds).
#[tauri::command]
async fn check_update(handle: AppHandle) -> Answer<Option<UpdateInfo>> {
    use tauri_plugin_updater::UpdaterExt;
    let found = handle
        .updater()
        .map_err(update_error)?
        .check()
        .await
        .map_err(update_error)?;
    Ok(found.map(|update| UpdateInfo {
        mandatory: update
            .raw_json
            .get("mandatory")
            .and_then(serde_json::Value::as_bool)
            .unwrap_or(false),
        current: update.current_version.clone(),
        version: update.version,
        notes: update.body,
    }))
}

/// Downloads the newer version, checks its signature, installs it and restarts.
/// The interface asks the creator first.
#[tauri::command]
async fn install_update(handle: AppHandle) -> Answer<()> {
    use tauri_plugin_updater::UpdaterExt;
    let update = handle
        .updater()
        .map_err(update_error)?
        .check()
        .await
        .map_err(update_error)?
        .ok_or_else(|| {
            CommandError::owned("no_update".to_owned(), "already up to date".to_owned())
        })?;
    use tauri::Emitter;
    let mut downloaded: u64 = 0;
    let progress = handle.clone();
    update
        .download_and_install(
            move |chunk, total| {
                downloaded += chunk as u64;
                let _ = progress.emit("update-progress", UpdateProgress { downloaded, total });
            },
            || {},
        )
        .await
        .map_err(update_error)?;
    handle.restart()
}

/// Name and version of the Rust core, for the app's About line.
#[tauri::command]
fn core_info() -> CoreInfo {
    pilotblox_core::info()
}

// Commands that touch the disk, git or the network run off the main
// thread (`async`), so the window never freezes.

#[tauri::command(async)]
fn list_projects(app: App<'_>) -> Answer<Vec<ProjectRow>> {
    app.list_projects()
}

#[tauri::command(async)]
fn create_project(app: App<'_>, parent: PathBuf, name: String) -> Answer<ProjectInfo> {
    app.create_project(&parent, &name)
}

/// Where new games go unless the creator picks another folder: `Documents/PilotBlox`.
/// Made on first use, so creating a game never fails for a missing folder.
#[tauri::command]
fn default_games_folder() -> Option<String> {
    let home =
        std::env::var_os(if cfg!(windows) { "USERPROFILE" } else { "HOME" }).map(PathBuf::from)?;
    let documents = home.join("Documents");
    let base = if documents.is_dir() { documents } else { home };
    let folder = base.join("PilotBlox");
    std::fs::create_dir_all(&folder).ok()?;
    Some(folder.to_string_lossy().into_owned())
}

#[tauri::command(async)]
fn add_project(app: App<'_>, path: PathBuf) -> Answer<ProjectInfo> {
    app.add_project(&path)
}

#[tauri::command(async)]
fn forget_project(app: App<'_>, path: PathBuf) -> Answer<bool> {
    app.forget_project(&path)
}

#[tauri::command(async)]
fn project_history(app: App<'_>, path: PathBuf, limit: usize) -> Answer<Vec<CommitSummary>> {
    app.history(&path, limit)
}

#[tauri::command(async)]
fn commit_diff(app: App<'_>, path: PathBuf, id: String) -> Answer<CommitDiff> {
    app.commit_diff(&path, &id)
}

#[tauri::command(async)]
fn working_changes(app: App<'_>, path: PathBuf) -> Answer<Vec<WorkingChange>> {
    app.working_changes(&path)
}

#[tauri::command(async)]
fn commit_changes(app: App<'_>, path: PathBuf, message: String) -> Answer<Option<CommitSummary>> {
    app.commit_changes(&path, &message)
}

#[tauri::command(async)]
fn project_files(app: App<'_>, path: PathBuf) -> Answer<FileList> {
    app.project_files(&path)
}

#[tauri::command(async)]
fn read_project_file(app: App<'_>, path: PathBuf, file: String) -> Answer<FileText> {
    app.read_project_file(&path, &file)
}

#[tauri::command(async)]
fn write_project_file(
    app: App<'_>,
    path: PathBuf,
    file: String,
    text: String,
    expected: Option<String>,
) -> Answer<FileText> {
    app.write_project_file(&path, &file, &text, expected.as_deref())
}

#[tauri::command(async)]
fn head_file(app: App<'_>, path: PathBuf, file: String) -> Answer<Option<String>> {
    app.head_file(&path, &file)
}

#[tauri::command(async)]
fn working_diff(app: App<'_>, path: PathBuf) -> Answer<Vec<FileChange>> {
    app.working_diff(&path)
}

#[tauri::command(async)]
fn discard_change(app: App<'_>, path: PathBuf, file: String) -> Answer<()> {
    app.discard_change(&path, &file)
}

#[tauri::command(async)]
fn repo_remote(app: App<'_>, path: PathBuf) -> Answer<RemoteStatus> {
    app.repo_remote(&path)
}

#[tauri::command(async)]
fn set_repo_remote(
    app: App<'_>,
    path: PathBuf,
    url: Option<String>,
    auto_sync: bool,
) -> Answer<RemoteStatus> {
    app.set_repo_remote(&path, url.as_deref(), auto_sync)
}

#[tauri::command(async)]
fn sync_repo(app: App<'_>, path: PathBuf, auto: bool) -> Answer<Option<SyncReport>> {
    app.sync_repo(&path, auto)
}

#[tauri::command(async)]
fn git_token_status(app: App<'_>) -> Answer<KeyStatus> {
    app.git_token_status()
}

#[tauri::command(async)]
fn save_git_token(app: App<'_>, token: String) -> Answer<KeyStatus> {
    app.save_git_token(&token)
}

#[tauri::command(async)]
fn forget_git_token(app: App<'_>) -> Answer<KeyStatus> {
    app.forget_git_token()
}

#[tauri::command(async)]
fn new_image(
    app: App<'_>,
    kind: String,
    title: String,
    about: String,
    scene: String,
) -> Answer<serde_json::Value> {
    if !app.images_on_codex() {
        return app.new_image(&UreqTransport::new(), &kind, &title, &about, &scene);
    }
    // On the creator's own ChatGPT plan: the server writes the request, Codex makes the picture here.
    let status = own_codex::status();
    if !status.found {
        return Err(CommandError::new(
            "codex_not_found",
            "Codex is not installed",
        ));
    }
    if !status.signed_in {
        return Err(CommandError::new(
            "codex_signed_out",
            "Codex is not signed in",
        ));
    }
    let prompt = app.own_image_prompt(&UreqTransport::new(), &kind, &title, &about, &scene)?;
    let png =
        own_codex::make_image(&prompt, own_codex::IMAGE_LIMIT).map_err(
            |failure| match failure {
                own_codex::ImageFailure::NotFound => {
                    CommandError::new("codex_not_found", "Codex is not installed")
                }
                own_codex::ImageFailure::Limit => {
                    CommandError::new("codex_limit", "the ChatGPT plan's usage limit was reached")
                }
                own_codex::ImageFailure::TimedOut => CommandError::new(
                    "codex_image_failed",
                    "Codex took too long to make the image",
                ),
                own_codex::ImageFailure::NoImage(why) => {
                    CommandError::new("codex_image_failed", why)
                }
            },
        )?;
    use base64::Engine as _;
    let size = if kind == "icon" {
        "1024x1024"
    } else {
        "1536x1024"
    };
    Ok(serde_json::json!({
        "kind": kind,
        "size": size,
        "png": base64::engine::general_purpose::STANDARD.encode(png),
        "priceUsd": 0,
        "own": "codex",
    }))
}

/// Whether tests run without asking (cloud tests, opening Studio for a play test).
#[tauri::command]
fn auto_tests(app: App<'_>) -> bool {
    app.auto_tests_on()
}

#[tauri::command]
fn set_auto_tests(app: App<'_>, on: bool) -> Answer<bool> {
    app.set_auto_tests(on)
}

#[tauri::command]
fn image_account(app: App<'_>) -> &'static str {
    if app.images_on_codex() {
        "codex"
    } else {
        "credits"
    }
}

#[tauri::command]
fn set_image_account(app: App<'_>, account: String) -> Answer<&'static str> {
    let on = match account.as_str() {
        "codex" => true,
        "credits" => false,
        _ => return Err(CommandError::new("invalid", "unknown image account")),
    };
    app.set_images_on_codex(on)?;
    Ok(if on { "codex" } else { "credits" })
}

#[tauri::command(async)]
fn save_project_image(app: App<'_>, path: PathBuf, file: String, png: String) -> Answer<String> {
    app.save_project_image(&path, &file, &png)
}

#[tauri::command(async)]
fn project_images(app: App<'_>, path: PathBuf) -> Answer<Vec<launch::GalleryImage>> {
    app.project_images(&path)
}

#[tauri::command(async)]
fn delete_project_image(app: App<'_>, path: PathBuf, file: String) -> Answer<()> {
    app.delete_project_image(&path, &file)
}

#[tauri::command(async)]
fn resolve_experience(app: App<'_>, link: String) -> Answer<experience::Experience> {
    app.resolve_experience(&UreqTransport::new(), &link)
}

#[tauri::command(async)]
fn studio_status(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.studio_status(&path)
}

#[tauri::command(async)]
fn studio_install(app: App<'_>) -> Answer<serde_json::Value> {
    Ok(app.studio_install())
}

#[tauri::command(async)]
fn set_studio_path(app: App<'_>, path: Option<PathBuf>) -> Answer<serde_json::Value> {
    app.set_studio_path(path.as_deref())
}

#[tauri::command(async)]
fn launch_studio(app: App<'_>) -> Answer<()> {
    app.launch_studio()
}

#[tauri::command(async)]
fn open_in_studio(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.open_in_studio(&path)
}

#[tauri::command(async)]
fn studio_play(app: App<'_>, path: PathBuf, start: bool) -> Answer<serde_json::Value> {
    app.studio_play(&path, start)
}

#[tauri::command(async)]
fn studio_output(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.studio_output(&path)
}

/// The host of PilotBlox's server, for the telemetry Secret's domain.
#[tauri::command]
fn server_host() -> String {
    let url = account::server_url();
    let rest = url.split("://").nth(1).unwrap_or(&url);
    rest.split(['/', ':']).next().unwrap_or(rest).to_owned()
}

#[tauri::command(async)]
fn revert_commit(app: App<'_>, path: PathBuf, id: String) -> Answer<CommitSummary> {
    app.revert_commit(&path, &id)
}

#[tauri::command(async)]
fn run_checks(app: App<'_>, path: PathBuf) -> Answer<Vec<StepReport>> {
    app.run_checks(&path)
}

#[tauri::command(async)]
fn project_settings(app: App<'_>, path: PathBuf) -> Answer<ProjectSettings> {
    app.project_settings(&path)
}

#[tauri::command(async)]
fn link_idea(app: App<'_>, path: PathBuf, idea_id: String) -> Answer<ProjectSettings> {
    app.link_idea(&path, &idea_id)
}

#[tauri::command(async)]
fn save_project_settings(
    app: App<'_>,
    path: PathBuf,
    settings: ProjectSettings,
) -> Answer<ProjectSettings> {
    app.save_project_settings(&path, settings)
}

/// Builds and publishes. Live only with `confirmed_place`, the place id the
/// confirmation dialog showed the creator. Retries wait on this worker thread.
#[tauri::command(async)]
fn publish(
    app: App<'_>,
    path: PathBuf,
    live: bool,
    confirmed_place: Option<u64>,
) -> Answer<Published> {
    app.publish(
        &path,
        live,
        confirmed_place,
        &UreqTransport::new(),
        &std::thread::sleep,
    )
}

#[tauri::command(async)]
fn account_status(app: App<'_>) -> Answer<account::AccountStatus> {
    app.account_status(&UreqTransport::new())
}

#[tauri::command(async)]
fn sign_in_start(app: App<'_>, email: String) -> Answer<()> {
    app.sign_in_start(&UreqTransport::new(), &email)
}

#[tauri::command(async)]
fn sign_in_verify(
    app: App<'_>,
    email: String,
    code: String,
    device_name: String,
    accept_terms: bool,
) -> Answer<account::AccountStatus> {
    app.sign_in_verify(
        &UreqTransport::new(),
        &email,
        &code,
        &device_name,
        accept_terms,
    )
}

#[tauri::command(async)]
fn sign_out(app: App<'_>) -> Answer<account::AccountStatus> {
    app.sign_out(&UreqTransport::new())
}

#[tauri::command(async)]
fn remove_device(app: App<'_>, device_id: String) -> Answer<account::AccountStatus> {
    app.remove_device(&UreqTransport::new(), &device_id)
}

/// The real link: tokens from the account, the bridge from pilotblox-bridge.
struct AppLink {
    handle: AppHandle,
}

impl Link for AppLink {
    fn token(&mut self, fresh: bool) -> Result<Option<String>, String> {
        let app = self.handle.state::<Backend<SystemStore>>();
        app.bridge_token(&UreqTransport::new(), fresh)
            .map_err(|e| e.message)
    }

    fn serve(
        &mut self,
        token: &str,
        on_open: &mut dyn FnMut(),
    ) -> Result<(), pilotblox_bridge::BridgeError> {
        let url = supervisor::bridge_url(&account::server_url());
        let handle = self.handle.clone();
        pilotblox_bridge::serve_with_events(&url, Some(token), on_open, move |raw| {
            handle.state::<Backend<SystemStore>>().answer_tool_call(raw)
        })
        .map(|_| ())
    }

    fn sleep(&mut self, duration: Duration) {
        std::thread::sleep(duration);
    }
}

#[tauri::command(async)]
fn set_agent_project(app: App<'_>, path: PathBuf) -> Answer<PathBuf> {
    app.set_agent_project(&path)
}

#[tauri::command]
fn pending_approval(app: App<'_>) -> Option<approvals::ApprovalRequest> {
    app.pending_approval()
}

#[tauri::command]
fn decide_approval(app: App<'_>, id: u64, approve: bool) -> bool {
    app.decide_approval(id, approve)
}

#[tauri::command(async)]
fn start_session(
    handle: AppHandle,
    app: App<'_>,
    task: String,
    kind: Option<String>,
    path: Option<PathBuf>,
) -> Answer<serde_json::Value> {
    if let Some(provider) = app.own_ai() {
        let project = app.run_project(path.as_deref())?;
        return start_own_session(handle, &app, provider, &task, kind.as_deref(), project);
    }
    app.start_session(
        &UreqTransport::new(),
        &task,
        kind.as_deref(),
        path.as_deref(),
    )
}

/// Starts an agent run on a game from inside the app (the clip session's scene
/// fixes), the way the agent card starts one: on the creator's own AI account
/// when chosen, else on PilotBlox's credits.
pub(crate) fn start_agent(
    handle: &AppHandle,
    task: &str,
    kind: &str,
    path: &std::path::Path,
) -> Result<serde_json::Value, String> {
    let app = handle.state::<Backend<SystemStore>>();
    let answer = match app.own_ai() {
        Some(provider) => app.run_project(Some(path)).and_then(|project| {
            start_own_session(handle.clone(), &app, provider, task, Some(kind), project)
        }),
        None => app.start_session(&UreqTransport::new(), task, Some(kind), Some(path)),
    };
    answer.map_err(|e| e.message)
}

/// The app's side of a run on the creator's own Claude account, in one game.
struct OwnHost {
    handle: AppHandle,
    /// The game's id: every tool call of an agent run acts on it (none for ideas).
    project: Option<String>,
}

impl own_claude::Host for OwnHost {
    fn post(&self, path: &str, body: serde_json::Value) -> Result<serde_json::Value, String> {
        self.handle
            .state::<Backend<SystemStore>>()
            .own_session_call(&UreqTransport::new(), path, body)
            .map_err(|e| format!("{}: {}", e.code, e.message))
    }

    fn tool(&self, raw: &str) -> String {
        self.handle
            .state::<Backend<SystemStore>>()
            .answer_tool_call(&match &self.project {
                Some(id) => backend::with_project(raw, id),
                None => raw.to_owned(),
            })
    }
}

/// Starts a run on the creator's own AI account: Claude Code or Codex must be
/// installed and signed in; the server hands out the run, then the program
/// works in the background while the agent card follows it on the server.
fn start_own_session(
    handle: AppHandle,
    app: &Backend<SystemStore>,
    provider: own_claude::Provider,
    task: &str,
    kind: Option<&str>,
    project: PathBuf,
) -> Answer<serde_json::Value> {
    let (program, status): (Option<std::path::PathBuf>, fn() -> own_claude::ClaudeStatus) =
        match provider {
            own_claude::Provider::Claude => (own_claude::find_claude(), own_claude::status),
            own_claude::Provider::Codex => (own_codex::find_codex(), own_codex::status),
        };
    let Some(program) = program else {
        return Err(match provider {
            own_claude::Provider::Claude => CommandError::new(
                "claude_not_found",
                "install Claude Code and sign in to it, or switch back to PilotBlox credits",
            ),
            own_claude::Provider::Codex => CommandError::new(
                "codex_not_found",
                "install Codex and sign in to it, or switch back to PilotBlox credits",
            ),
        });
    };
    if !status().signed_in {
        return Err(match provider {
            own_claude::Provider::Claude => CommandError::new(
                "claude_signed_out",
                "sign in to Claude Code (run `claude` once and log in), then try again",
            ),
            own_claude::Provider::Codex => CommandError::new(
                "codex_signed_out",
                "sign in to Codex (run `codex login`), then try again",
            ),
        });
    }
    let reply = app.start_own_session(&UreqTransport::new(), provider, task, kind, &project)?;
    let started = own_claude::Started::from_reply(&reply)
        .ok_or_else(|| CommandError::new("server", "unexpected answer from the server"))?;
    let id = started.id.clone();
    let work_dir = app.own_run_dir(&id);
    let task = task.to_owned();
    let project_id = backend::Backend::<SystemStore>::project_id(&project);
    std::thread::spawn(move || {
        let host: Arc<dyn own_claude::Host> = Arc::new(OwnHost {
            handle,
            project: Some(project_id),
        });
        own_claude::run(
            host, provider, &program, &project, &work_dir, &started, &task,
        );
    });
    Ok(serde_json::json!({ "id": id }))
}

#[tauri::command(async)]
fn claude_status() -> own_claude::ClaudeStatus {
    own_claude::status()
}

#[tauri::command(async)]
fn codex_status() -> own_claude::ClaudeStatus {
    own_codex::status()
}

#[tauri::command]
fn open_codex_setup_page() -> Answer<()> {
    backend::open_codex_setup_page()
}

/// "credits", "claude" or "codex": who pays for the agent on this computer.
#[tauri::command]
fn ai_account(app: App<'_>) -> &'static str {
    app.own_ai().map_or("credits", own_claude::Provider::as_str)
}

#[tauri::command]
fn set_ai_account(app: App<'_>, account: String) -> Answer<&'static str> {
    let provider = match account.as_str() {
        "credits" => None,
        other => Some(
            own_claude::Provider::parse(other)
                .filter(|_| other != "own")
                .ok_or_else(|| CommandError::new("invalid", "unknown AI account"))?,
        ),
    };
    Ok(app
        .set_own_ai(provider)?
        .map_or("credits", own_claude::Provider::as_str))
}

#[tauri::command(async)]
fn open_claude_setup_page() -> Answer<()> {
    backend::open_claude_setup_page()
}

#[tauri::command]
fn own_claude_on(app: App<'_>) -> bool {
    app.own_claude_on()
}

#[tauri::command]
fn set_own_claude(app: App<'_>, on: bool) -> Answer<bool> {
    app.set_own_claude(on)
}

#[tauri::command(async)]
fn new_idea(
    handle: AppHandle,
    app: App<'_>,
    theme: String,
    language: String,
    audience: Option<String>,
) -> Answer<serde_json::Value> {
    let program = own_idea_program(&app)?;
    let reply = app.new_idea(
        &UreqTransport::new(),
        &theme,
        &language,
        program.as_ref().map(|(p, _)| p.as_str()),
        audience.as_deref().unwrap_or(""),
    )?;
    follow_own_idea(handle, &app, program, &reply);
    Ok(reply)
}

/// Claude Code, when the creator picked their Claude plan for the AI work:
/// ideas then run on it too. It must be installed and signed in.
fn own_idea_program(
    app: &Backend<SystemStore>,
) -> Answer<Option<(own_claude::Provider, std::path::PathBuf)>> {
    match app.own_ai() {
        None => Ok(None),
        Some(own_claude::Provider::Claude) => {
            let Some(program) = own_claude::find_claude() else {
                return Err(CommandError::new(
                    "claude_not_found",
                    "install Claude Code and sign in to it, or switch back to PilotBlox credits",
                ));
            };
            if !own_claude::status().signed_in {
                return Err(CommandError::new(
                    "claude_signed_out",
                    "sign in to Claude Code (run `claude` once and log in), then try again",
                ));
            }
            Ok(Some((own_claude::Provider::Claude, program)))
        }
        Some(own_claude::Provider::Codex) => {
            let Some(program) = own_codex::find_codex() else {
                return Err(CommandError::new(
                    "codex_not_found",
                    "install Codex and sign in to it, or switch back to PilotBlox credits",
                ));
            };
            if !own_codex::status().signed_in {
                return Err(CommandError::new(
                    "codex_signed_out",
                    "sign in to Codex (run `codex login`), then try again",
                ));
            }
            Ok(Some((own_claude::Provider::Codex, program)))
        }
    }
}

/// Answers an idea's model calls in the background while the screen follows the job.
fn follow_own_idea(
    handle: AppHandle,
    app: &Backend<SystemStore>,
    program: Option<(own_claude::Provider, std::path::PathBuf)>,
    reply: &serde_json::Value,
) {
    let (Some((provider, program)), Some(job)) = (
        program,
        reply
            .get("jobId")
            .and_then(|j| j.as_str())
            .filter(|j| own_ideas::valid_id(j)),
    ) else {
        return;
    };
    if reply.get("own").and_then(|o| o.as_str()) != Some(provider.as_str()) {
        return;
    }
    let work_dir = app.own_run_dir(&format!("idea-{job}"));
    let job = job.to_owned();
    std::thread::spawn(move || {
        let host: Arc<dyn own_ideas::IdeaHost> = Arc::new(OwnHost {
            handle,
            project: None,
        });
        own_ideas::follow(host, provider, program, work_dir, job);
    });
}

impl own_ideas::IdeaHost for OwnHost {
    fn job(&self, id: &str) -> Result<serde_json::Value, String> {
        self.handle
            .state::<Backend<SystemStore>>()
            .idea_job(&UreqTransport::new(), id)
            .map_err(|e| format!("{}: {}", e.code, e.message))
    }

    fn answer(&self, job: &str, step: &str, body: serde_json::Value) -> Result<(), String> {
        self.handle
            .state::<Backend<SystemStore>>()
            .answer_idea_step(&UreqTransport::new(), job, step, body)
            .map(|_| ())
            .map_err(|e| format!("{}: {}", e.code, e.message))
    }
}

#[tauri::command(async)]
fn review_idea(
    handle: AppHandle,
    app: App<'_>,
    id: String,
    focus: String,
    language: String,
    change: Option<String>,
    audience: Option<String>,
) -> Answer<serde_json::Value> {
    let program = own_idea_program(&app)?;
    let reply = app.review_idea(
        &UreqTransport::new(),
        &id,
        &focus,
        &language,
        change.as_deref().unwrap_or(""),
        program.as_ref().map(|(p, _)| p.as_str()),
        audience.as_deref().unwrap_or(""),
    )?;
    follow_own_idea(handle, &app, program, &reply);
    Ok(reply)
}

/// Rewrites a card of the improvement board (Grow); followed with `idea_job`.
#[tauri::command(async)]
fn polish_card(
    handle: AppHandle,
    app: App<'_>,
    text: String,
    game: String,
    audience: String,
    language: String,
) -> Answer<serde_json::Value> {
    let program = own_idea_program(&app)?;
    let reply = app.polish_card(
        &UreqTransport::new(),
        &text,
        &game,
        &audience,
        &language,
        program.as_ref().map(|(p, _)| p.as_str()),
    )?;
    follow_own_idea(handle, &app, program, &reply);
    Ok(reply)
}

#[tauri::command(async)]
fn set_project_audience(app: App<'_>, path: PathBuf, audience: String) -> Answer<ProjectSettings> {
    app.set_project_audience(&path, &audience)
}

/// Creates the game's private repository on GitHub, makes it the remote and sends the first commit.
#[tauri::command(async)]
fn create_github_repo(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.create_github_repo(&UreqTransport::new(), &path)
}

/// Opens GitHub's page to make an access token (a fixed address).
#[tauri::command]
fn open_github_token_page() -> Answer<()> {
    backend::open_github_token_page()
}

#[tauri::command(async)]
fn idea_job(app: App<'_>, id: String) -> Answer<serde_json::Value> {
    let mut job = app.idea_job(&UreqTransport::new(), &id)?;
    // The calls' instructions are for Claude Code only, not for the screen.
    if let Some(map) = job.as_object_mut() {
        map.remove("steps");
    }
    Ok(job)
}

#[tauri::command(async)]
fn billing_status(app: App<'_>) -> Answer<serde_json::Value> {
    app.billing_status(&UreqTransport::new())
}

#[tauri::command(async)]
fn upgrade_plan(app: App<'_>, plan: String) -> Answer<serde_json::Value> {
    app.upgrade_plan(&UreqTransport::new(), &plan)
}

#[tauri::command(async)]
fn subscribe(app: App<'_>, plan: String) -> Answer<String> {
    app.subscribe(&UreqTransport::new(), &plan)
}

#[tauri::command(async)]
fn list_ideas(app: App<'_>) -> Answer<serde_json::Value> {
    app.ideas(&UreqTransport::new())
}

#[tauri::command]
fn project_id(path: PathBuf) -> String {
    Backend::<SystemStore>::project_id(&path)
}

#[tauri::command(async)]
fn schedules(app: App<'_>) -> Answer<serde_json::Value> {
    app.schedules(&UreqTransport::new())
}

#[tauri::command(async)]
fn save_schedule(
    app: App<'_>,
    path: PathBuf,
    schedule: serde_json::Value,
) -> Answer<serde_json::Value> {
    app.save_schedule(&UreqTransport::new(), &path, schedule)
}

#[tauri::command(async)]
fn autonomy_start(app: App<'_>, path: PathBuf, max_cycles: u32) -> Answer<serde_json::Value> {
    app.autonomy_start(&UreqTransport::new(), &path, max_cycles)
}

#[tauri::command(async)]
fn export_account(app: App<'_>, handle: AppHandle) -> Answer<String> {
    let folder = handle
        .path()
        .download_dir()
        .map_err(|e| CommandError::owned("io".to_owned(), e.to_string()))?;
    app.export_account(&UreqTransport::new(), &folder)
        .map(|p| p.to_string_lossy().into_owned())
}

#[tauri::command(async)]
fn delete_account(app: App<'_>, confirm_email: String) -> Answer<account::AccountStatus> {
    app.delete_account(&UreqTransport::new(), &confirm_email)
}

#[tauri::command(async)]
fn notifications(app: App<'_>) -> Answer<serde_json::Value> {
    app.notifications(&UreqTransport::new())
}

#[tauri::command(async)]
fn notifications_read(app: App<'_>) -> Answer<serde_json::Value> {
    app.notifications_read(&UreqTransport::new())
}

#[tauri::command(async)]
fn telemetry_list(app: App<'_>) -> Answer<serde_json::Value> {
    app.telemetry_list(&UreqTransport::new())
}

#[tauri::command(async)]
fn telemetry_create(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.telemetry_create(&UreqTransport::new(), &path)
}

#[tauri::command(async)]
fn telemetry_revoke(app: App<'_>, id: String) -> Answer<serde_json::Value> {
    app.telemetry_revoke(&UreqTransport::new(), &id)
}

#[tauri::command(async)]
fn telemetry_install(app: App<'_>, id: String) -> Answer<serde_json::Value> {
    app.telemetry_install(&UreqTransport::new(), &id)
}

#[tauri::command(async)]
fn telemetry_summary(app: App<'_>, id: String) -> Answer<serde_json::Value> {
    app.telemetry_summary(&UreqTransport::new(), &id)
}

#[tauri::command(async)]
fn telemetry_days(app: App<'_>, id: String) -> Answer<serde_json::Value> {
    app.telemetry_days(&UreqTransport::new(), &id)
}

#[tauri::command(async)]
fn autonomy_runs(app: App<'_>) -> Answer<serde_json::Value> {
    app.autonomy_runs(&UreqTransport::new())
}

#[tauri::command(async)]
fn autonomy_stop(app: App<'_>, id: String) -> Answer<serde_json::Value> {
    app.autonomy_stop(&UreqTransport::new(), &id)
}

#[tauri::command(async)]
fn delete_schedule(app: App<'_>, id: String) -> Answer<serde_json::Value> {
    app.delete_schedule(&UreqTransport::new(), &id)
}

/// The tray menu's two items, renamed by the interface when its language changes.
struct TrayItems {
    open: MenuItem<tauri::Wry>,
    quit: MenuItem<tauri::Wry>,
}

#[tauri::command]
fn set_tray_labels(items: State<'_, TrayItems>, open: String, quit: String) -> Answer<()> {
    let fail = |e: tauri::Error| CommandError::owned("tray".to_owned(), e.to_string());
    items.open.set_text(open).map_err(fail)?;
    items.quit.set_text(quit).map_err(fail)?;
    Ok(())
}

fn show_main(app: &AppHandle) {
    if let Some(window) = app.get_webview_window("main") {
        let _ = window.unminimize();
        let _ = window.show();
        let _ = window.set_focus();
    }
}

#[tauri::command(async)]
fn usage(app: App<'_>) -> Answer<serde_json::Value> {
    app.usage(&UreqTransport::new())
}

#[tauri::command(async)]
fn license_status(app: App<'_>) -> backend::LicenseStatus {
    app.license_status(&UreqTransport::new())
}

#[tauri::command(async)]
fn launch_overview(app: App<'_>, path: PathBuf) -> Answer<launch::LaunchOverview> {
    app.launch_overview(&path)
}

#[tauri::command(async)]
fn launch_image(app: App<'_>, path: PathBuf, file: String) -> Answer<String> {
    app.launch_image(&path, &file)
}

#[tauri::command(async)]
fn launch_products_plan(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.launch_products_plan(&path, &UreqTransport::new())
}

#[tauri::command(async)]
fn roblox_server_size(app: App<'_>, path: PathBuf, confirmed_universe: u64) -> Answer<u32> {
    app.roblox_server_size(
        &path,
        confirmed_universe,
        &pilotblox_roblox::UreqWebTransport::new(),
    )
}

#[tauri::command(async)]
fn roblox_studio_api_access(app: App<'_>, path: PathBuf) -> Answer<()> {
    app.roblox_studio_api_access(&path, &pilotblox_roblox::UreqWebTransport::new())
}

#[tauri::command(async)]
fn roblox_questionnaire_fetch(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.roblox_questionnaire_fetch(&path, &pilotblox_roblox::UreqWebTransport::new())
}

#[tauri::command(async)]
fn roblox_questionnaire_preview(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.roblox_questionnaire_preview(&path, &pilotblox_roblox::UreqWebTransport::new())
}

#[tauri::command(async)]
fn roblox_questionnaire_submit(
    app: App<'_>,
    path: PathBuf,
    confirmed_universe: u64,
) -> Answer<serde_json::Value> {
    app.roblox_questionnaire_submit(
        &path,
        confirmed_universe,
        &pilotblox_roblox::UreqWebTransport::new(),
    )
}

#[tauri::command(async)]
fn launch_passes_plan(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.launch_passes_plan(&path, &pilotblox_roblox::UreqWebTransport::new())
}

#[tauri::command(async)]
fn launch_passes_apply(app: App<'_>, path: PathBuf, token: String) -> Answer<serde_json::Value> {
    app.launch_passes_apply(&path, &token, &pilotblox_roblox::UreqWebTransport::new())
}

#[tauri::command(async)]
fn launch_products_apply(app: App<'_>, path: PathBuf, token: String) -> Answer<serde_json::Value> {
    app.launch_products_apply(&path, &token, &UreqTransport::new(), &std::thread::sleep)
}

#[tauri::command(async)]
fn launch_images(
    app: App<'_>,
    path: PathBuf,
    confirmed_place: u64,
) -> Answer<pilotblox_roblox::PageImages> {
    app.launch_images(
        &path,
        confirmed_place,
        &UreqTransport::new(),
        &std::thread::sleep,
    )
}

#[tauri::command(async)]
fn ads_overview(app: App<'_>, path: PathBuf) -> Answer<serde_json::Value> {
    app.ads_overview(&path, &UreqTransport::new())
}

#[tauri::command(async)]
fn ads_set_ceiling(app: App<'_>, path: PathBuf, ceiling_usd: f64) -> Answer<f64> {
    app.ads_set_ceiling(&path, ceiling_usd)
}

#[tauri::command(async)]
#[allow(clippy::too_many_arguments)]
fn ads_create(
    app: App<'_>,
    path: PathBuf,
    name: String,
    daily_budget_usd: f64,
    days: u32,
    creative_asset_ids: Vec<u64>,
    start_time: String,
    payment_type: String,
) -> Answer<pilotblox_roblox::Campaign> {
    app.ads_create(
        &path,
        &name,
        daily_budget_usd,
        days,
        creative_asset_ids,
        &start_time,
        &payment_type,
        &UreqTransport::new(),
    )
}

#[tauri::command(async)]
fn ads_set_status(
    app: App<'_>,
    path: PathBuf,
    campaign_id: String,
    active: bool,
) -> Answer<pilotblox_roblox::Campaign> {
    app.ads_set_status(&path, &campaign_id, active, &UreqTransport::new())
}

#[tauri::command(async)]
fn ads_set_budget(
    app: App<'_>,
    path: PathBuf,
    campaign_id: String,
    daily_budget_usd: f64,
) -> Answer<pilotblox_roblox::Campaign> {
    app.ads_set_budget(&path, &campaign_id, daily_budget_usd, &UreqTransport::new())
}

#[tauri::command(async)]
fn open_creator_hub(app: App<'_>, url: String) -> Answer<()> {
    app.open_creator_hub(&url)
}

#[tauri::command(async)]
fn wallet(app: App<'_>) -> Answer<serde_json::Value> {
    app.wallet(&UreqTransport::new())
}

#[tauri::command(async)]
fn wallet_topup(app: App<'_>, amount_usd: u32, accept_used_credit: bool) -> Answer<String> {
    app.wallet_topup(&UreqTransport::new(), amount_usd, accept_used_credit)
}

#[tauri::command(async)]
fn refund_topup(app: App<'_>, topup_id: String) -> Answer<serde_json::Value> {
    app.refund_topup(&UreqTransport::new(), &topup_id)
}

#[tauri::command(async)]
fn set_auto_topup(app: App<'_>, settings: backend::AutoTopUp) -> Answer<serde_json::Value> {
    app.set_auto_topup(&UreqTransport::new(), &settings)
}

#[tauri::command(async)]
fn set_limits(app: App<'_>, limits: SpendLimits) -> Answer<serde_json::Value> {
    app.set_limits(&UreqTransport::new(), &limits)
}

#[tauri::command(async)]
fn list_sessions(app: App<'_>) -> Answer<serde_json::Value> {
    app.sessions(&UreqTransport::new())
}

#[tauri::command(async)]
fn session_progress(app: App<'_>, id: String) -> Answer<serde_json::Value> {
    app.session(&UreqTransport::new(), &id)
}

#[tauri::command(async)]
fn stop_session(app: App<'_>, id: String) -> Answer<serde_json::Value> {
    // A run on the creator's own account stops here at once; the server is told too.
    own_claude::request_stop(&id);
    app.stop_session(&UreqTransport::new(), &id)
}

#[tauri::command]
fn bridge_status(state: State<'_, SharedState>) -> BridgeState {
    state
        .lock()
        .map(|s| s.clone())
        .unwrap_or(BridgeState::SignedOut)
}

#[tauri::command(async)]
fn key_status(app: App<'_>) -> Answer<KeyStatus> {
    app.key_status()
}

#[tauri::command(async)]
fn save_key(app: App<'_>, key: String) -> Answer<KeyStatus> {
    app.save_key(&key)
}

#[tauri::command(async)]
fn forget_key(app: App<'_>) -> Answer<KeyStatus> {
    app.forget_key()
}

#[tauri::command(async)]
fn check_key(app: App<'_>) -> Answer<KeyReport> {
    app.check_key(&UreqTransport::new())
}

/// Who is signed in to Roblox (decision 14), checked with Roblox.
#[tauri::command(async)]
fn roblox_status(app: App<'_>) -> Answer<backend::RobloxStatus> {
    app.roblox_status(&pilotblox_roblox::UreqWebTransport::new())
}

/// Opens Roblox's login page in an app window and keeps the session in the
/// system vault once the creator signs in.
#[tauri::command]
async fn roblox_sign_in(handle: AppHandle) -> Answer<pilotblox_roblox::RobloxAccount> {
    let window_handle = handle.clone();
    let session =
        tauri::async_runtime::spawn_blocking(move || roblox_login::catch_session(&window_handle))
            .await
            .map_err(|e| CommandError::new("login_failed", e))??;
    let app = handle.state::<Backend<SystemStore>>();
    app.save_roblox_session(&session, &pilotblox_roblox::UreqWebTransport::new())
}

#[tauri::command(async)]
fn roblox_sign_out(app: App<'_>) -> Answer<backend::RobloxStatus> {
    app.roblox_sign_out(&pilotblox_roblox::UreqWebTransport::new())
}

#[tauri::command(async)]
fn roblox_create_experience(
    app: App<'_>,
    path: PathBuf,
    name: String,
) -> Answer<pilotblox_roblox::NewExperience> {
    app.roblox_create_experience(&path, &name, &pilotblox_roblox::UreqWebTransport::new())
}

#[tauri::command(async)]
fn roblox_page_text(
    app: App<'_>,
    path: PathBuf,
    confirmed_universe: u64,
) -> Answer<pilotblox_roblox::PageTextSent> {
    app.roblox_page_text(
        &path,
        confirmed_universe,
        &pilotblox_roblox::UreqWebTransport::new(),
        &std::thread::sleep,
    )
}

#[tauri::command(async)]
fn roblox_make_public(app: App<'_>, path: PathBuf, confirmed_universe: u64) -> Answer<()> {
    app.roblox_make_public(
        &path,
        confirmed_universe,
        &pilotblox_roblox::UreqWebTransport::new(),
    )
}

/// The toolchain binary ships next to the app (in development both are in
/// `target/<profile>`).
fn toolchain_exe() -> PathBuf {
    let name = if cfg!(windows) {
        "pilotblox-toolchain.exe"
    } else {
        "pilotblox-toolchain"
    };
    std::env::current_exe()
        .map(|exe| exe.with_file_name(name))
        .unwrap_or_else(|_| PathBuf::from(name))
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    #[cfg(target_os = "linux")]
    software_rendering_if_needed();
    tauri::Builder::default()
        // First, so a second copy hands over to this one (shows its window) and quits:
        // two copies would replace each other's bridge forever ("Connecting...") and
        // race over the session.
        .plugin(tauri_plugin_single_instance::init(|app, _args, _cwd| {
            show_main(app)
        }))
        // Folder picker and message boxes only: the capability allows "dialog:allow-open" and
        // "dialog:allow-message" (window.confirm before an external effect), nothing else.
        .plugin(tauri_plugin_dialog::init())
        // Updates (F5.4): signed packages from our feed, checked with the key in tauri.conf.json.
        .plugin(tauri_plugin_updater::Builder::new().build())
        .setup(|app| {
            app.manage(clips::ClipsService::default());
            app.manage(showcase::Showcase::default());
            showcase::init(app.handle());
            clips::resume(app.handle().clone());
            let data_dir = app.path().app_data_dir()?;
            app.manage(Backend::new(&data_dir, SystemStore::new(), toolchain_exe()));
            let state: SharedState = Arc::new(Mutex::new(BridgeState::SignedOut));
            app.manage(state.clone());
            let mut link = AppLink {
                handle: app.handle().clone(),
            };
            std::thread::Builder::new()
                .name("bridge".into())
                .spawn(move || {
                    supervisor::run(&mut link, &state, &AtomicBool::new(false));
                })?;

            // In the tray, so scheduled runs keep working with the window closed.
            let open = MenuItem::with_id(app, "open", "Open PilotBlox", true, None::<&str>)?;
            let quit = MenuItem::with_id(app, "quit", "Quit", true, None::<&str>)?;
            let menu = Menu::with_items(app, &[&open, &quit])?;
            let mut tray = TrayIconBuilder::with_id("pilotblox")
                .tooltip("PilotBlox")
                .menu(&menu)
                .show_menu_on_left_click(false)
                .on_menu_event(|app, event| match event.id.as_ref() {
                    "open" => show_main(app),
                    "quit" => app.exit(0),
                    _ => {}
                })
                .on_tray_icon_event(|tray, event| {
                    if let TrayIconEvent::Click {
                        button: MouseButton::Left,
                        button_state: MouseButtonState::Up,
                        ..
                    } = event
                    {
                        show_main(tray.app_handle());
                    }
                });
            if let Some(icon) = app.default_window_icon() {
                tray = tray.icon(icon.clone());
            }
            tray.build(app)?;
            app.manage(TrayItems { open, quit });
            Ok(())
        })
        // Closing the main window keeps PilotBlox running in the tray; "Quit"
        // ends it. Other windows (the Roblox login) really close.
        .on_window_event(|window, event| {
            if window.label() != "main" {
                return;
            }
            if let WindowEvent::CloseRequested { api, .. } = event {
                api.prevent_close();
                let _ = window.hide();
            }
        })
        .invoke_handler(tauri::generate_handler![
            core_info,
            clips::start_clips,
            clips::open_clips_link,
            showcase::showcase_start,
            showcase::showcase_status,
            showcase::showcase_cancel,
            showcase::showcase_study_check,
            showcase::showcase_studied,
            list_projects,
            create_project,
            add_project,
            forget_project,
            project_history,
            commit_diff,
            working_changes,
            commit_changes,
            revert_commit,
            run_checks,
            project_settings,
            save_project_settings,
            link_idea,
            publish,
            account_status,
            bridge_status,
            start_session,
            default_games_folder,
            claude_status,
            codex_status,
            open_codex_setup_page,
            ai_account,
            set_ai_account,
            image_account,
            set_image_account,
            open_claude_setup_page,
            own_claude_on,
            set_own_claude,
            list_sessions,
            session_progress,
            stop_session,
            pending_approval,
            decide_approval,
            set_agent_project,
            new_idea,
            review_idea,
            polish_card,
            set_project_audience,
            auto_tests,
            set_auto_tests,
            idea_job,
            create_github_repo,
            open_github_token_page,
            subscribe,
            upgrade_plan,
            billing_status,
            list_ideas,
            usage,
            wallet,
            license_status,
            check_update,
            launch_overview,
            launch_image,
            launch_products_plan,
            launch_products_apply,
            launch_passes_plan,
            launch_passes_apply,
            roblox_questionnaire_fetch,
            roblox_studio_api_access,
            roblox_server_size,
            roblox_questionnaire_preview,
            roblox_questionnaire_submit,
            launch_images,
            open_creator_hub,
            ads_overview,
            ads_set_ceiling,
            ads_create,
            ads_set_status,
            ads_set_budget,
            install_update,
            wallet_topup,
            refund_topup,
            set_auto_topup,
            set_limits,
            project_id,
            schedules,
            save_schedule,
            delete_schedule,
            autonomy_start,
            autonomy_runs,
            telemetry_list,
            notifications,
            export_account,
            delete_account,
            notifications_read,
            telemetry_create,
            telemetry_revoke,
            telemetry_install,
            telemetry_days,
            telemetry_summary,
            autonomy_stop,
            set_tray_labels,
            sign_in_start,
            sign_in_verify,
            sign_out,
            remove_device,
            key_status,
            save_key,
            forget_key,
            check_key,
            roblox_status,
            roblox_sign_in,
            roblox_sign_out,
            roblox_create_experience,
            roblox_page_text,
            roblox_make_public,
            project_files,
            read_project_file,
            write_project_file,
            head_file,
            working_diff,
            discard_change,
            repo_remote,
            set_repo_remote,
            sync_repo,
            git_token_status,
            save_git_token,
            forget_git_token,
            new_image,
            save_project_image,
            project_images,
            delete_project_image,
            resolve_experience,
            studio_status,
            studio_install,
            set_studio_path,
            open_in_studio,
            launch_studio,
            studio_play,
            studio_output,
            server_host,
        ])
        .build(tauri::generate_context!())
        .expect("error while building the PilotBlox app")
        .run(|app, event| {
            if let tauri::RunEvent::Exit = event {
                app.state::<clips::ClipsService>().stop();
                studio::stop_keeper();
            }
        });
}

/// Without a GPU (a VM, WSL, some remote desktops) WebKitGTK opens a blank
/// window; drawing in software fixes it (finding of F0.5). Decided from what
/// the machine shows; a variable the user already set wins.
#[cfg_attr(not(target_os = "linux"), allow(dead_code))]
pub fn needs_software_rendering(has_render_node: bool, proc_version: &str, user_set: bool) -> bool {
    if user_set {
        return false;
    }
    !has_render_node || proc_version.to_ascii_lowercase().contains("microsoft")
}

#[cfg(target_os = "linux")]
fn software_rendering_if_needed() {
    let has_render_node = std::fs::read_dir("/dev/dri")
        .map(|dir| {
            dir.flatten()
                .any(|e| e.file_name().to_string_lossy().starts_with("renderD"))
        })
        .unwrap_or(false);
    let proc_version = std::fs::read_to_string("/proc/version").unwrap_or_default();
    let user_set = std::env::var_os("WEBKIT_DISABLE_DMABUF_RENDERER").is_some()
        || std::env::var_os("WEBKIT_DISABLE_COMPOSITING_MODE").is_some();
    if !needs_software_rendering(has_render_node, &proc_version, user_set) {
        return;
    }
    // The variables must be set before WebKit starts; the app restarts itself
    // once with them (the child sees them set and does not restart again).
    let Ok(exe) = std::env::current_exe() else {
        return;
    };
    let status = std::process::Command::new(exe)
        .args(std::env::args_os().skip(1))
        .env("WEBKIT_DISABLE_DMABUF_RENDERER", "1")
        .env("WEBKIT_DISABLE_COMPOSITING_MODE", "1")
        .status();
    if let Ok(status) = status {
        std::process::exit(status.code().unwrap_or(0));
    }
}

#[cfg(test)]
mod rendering_tests {
    use super::needs_software_rendering;

    #[test]
    fn software_rendering_without_gpu_or_under_wsl() {
        assert!(needs_software_rendering(
            false,
            "Linux version 6.8.0-45-generic",
            false
        ));
        assert!(needs_software_rendering(
            true,
            "Linux version 6.6.87.2-microsoft-standard-WSL2",
            false
        ));
        assert!(!needs_software_rendering(
            true,
            "Linux version 6.8.0-45-generic",
            false
        ));
        // The user's own setting wins.
        assert!(!needs_software_rendering(false, "", true));
    }
}
