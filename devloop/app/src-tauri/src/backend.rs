//! What the app's screens can ask the core to do, as plain functions over
//! a [`Backend`] so they are tested without a window. The Tauri commands in
//! `lib.rs` are thin wrappers.
//!
//! Every operation on an existing project requires its folder to be in the
//! project list: the web view never gets to name an arbitrary folder for a
//! commit or a revert. Errors cross to the interface as `{code, message}`.

use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use pilotblox_projects::remote::{RemoteStatus, SyncReport};
use pilotblox_projects::{
    CommitDiff, CommitSummary, FileChange, FileList, FileText, ProjectError, ProjectInfo,
    ProjectSettings, Registry, RegistryEntry, Repo, WorkingChange,
};
use pilotblox_roblox::{
    KeyReport, LiveConfirmation, PlaceTarget, PublishError, PublishMode, Published, SecretStore,
    Transport, Vault, VaultError, check_key, publish_place,
};
use pilotblox_toolchain::checks::{StepReport, check_build, check_format, check_tests};
use pilotblox_toolchain::lint::check_lint;
use serde::{Deserialize, Serialize};

/// The creator's spending caps, in dollars (sent to the server as is).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SpendLimits {
    pub session_usd: f64,
    pub daily_usd: f64,
    pub monthly_usd: f64,
}

/// The automatic top-up settings (checked again by the server).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AutoTopUp {
    pub enabled: bool,
    pub threshold_usd: f64,
    pub amount_usd: u32,
    /// Turning it on needs the consent that used credit is not refundable.
    #[serde(default)]
    pub accept_used_credit: bool,
}

/// Where a checkout may open (F5.11: a compromised server must not send the
/// browser anywhere): Paddle's own pages, and our site once it has a domain
/// (Paddle opens its checkout on the "default payment link": our site's
/// checkout page, published on pilotblox.com since 2026-11-21).
pub const CHECKOUT_HOSTS: &[&str] = &[
    "pilotblox.com",
    "www.pilotblox.com",
    "checkout.paddle.com",
    "sandbox-checkout.paddle.com",
    "buy.paddle.com",
    "sandbox-buy.paddle.com",
];

/// Whether a URL from the server is a Paddle checkout we may open in the
/// browser: https on an allowed host, no spaces or quotes, with a Paddle transaction id.
pub fn checkout_url_ok(url: &str) -> bool {
    let host = url
        .strip_prefix("https://")
        .and_then(|rest| rest.split(['/', '?', '#']).next())
        .unwrap_or_default();
    url.len() <= 2048
        && CHECKOUT_HOSTS.contains(&host)
        && !url.chars().any(|c| {
            c.is_whitespace() || c.is_control() || matches!(c, '"' | '\'' | '<' | '>' | '\\' | '`')
        })
        && url.contains("_ptxn=txn_")
}

/// Opens a checked URL in the default browser, without a shell.
fn open_in_browser(url: &str) -> Result<()> {
    if !checkout_url_ok(url) {
        return Err(CommandError::new(
            "checkout_failed",
            "not a checkout address",
        ));
    }
    spawn_browser(url)
}

/// GitHub's page to make an access token, in the browser.
pub fn open_github_token_page() -> Result<()> {
    spawn_browser(crate::github::TOKEN_PAGE)
}

/// Anthropic's page on installing Claude Code, for runs on the creator's own account.
pub const CLAUDE_CODE_SETUP_PAGE: &str = "https://code.claude.com/docs/en/setup";

pub fn open_claude_setup_page() -> Result<()> {
    spawn_browser(CLAUDE_CODE_SETUP_PAGE)
}

pub fn open_codex_setup_page() -> Result<()> {
    spawn_browser(crate::own_codex::CODEX_SETUP_PAGE)
}

/// Starts the default browser on a URL the caller already checked.
pub(crate) fn spawn_browser(url: &str) -> Result<()> {
    #[cfg(target_os = "windows")]
    let mut command = {
        let mut c = std::process::Command::new("rundll32.exe");
        c.args(["url.dll,FileProtocolHandler", url]);
        c
    };
    #[cfg(target_os = "macos")]
    let mut command = {
        let mut c = std::process::Command::new("open");
        c.arg(url);
        c
    };
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    let mut command = {
        let mut c = std::process::Command::new("xdg-open");
        c.arg(url);
        c
    };
    command
        .spawn()
        .map(|_| ())
        .map_err(|e| CommandError::new("browser_failed", e.to_string()))
}

/// The status shown for a checked (or refused) license.
fn license_view(
    checked: std::result::Result<&crate::license::License, &str>,
    offline: bool,
) -> LicenseStatus {
    match checked {
        Ok(license) => LicenseStatus {
            mode: if license.has("agent") {
                "full"
            } else {
                "reader"
            },
            plan: Some(license.plan.clone()),
            features: license.features.clone(),
            expires_at: Some(license.exp),
            reason: (!license.has("agent")).then(|| "no_plan".to_owned()),
            offline,
        },
        Err(reason) => LicenseStatus {
            mode: "reader",
            plan: None,
            features: Vec::new(),
            expires_at: None,
            reason: Some(reason.to_owned()),
            offline,
        },
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct CommandError {
    pub code: String,
    pub message: String,
}

impl CommandError {
    pub(crate) fn new(code: &'static str, message: impl ToString) -> Self {
        Self {
            code: code.to_owned(),
            message: message.to_string(),
        }
    }

    /// A code that comes from elsewhere (PilotBlox's server).
    pub(crate) fn owned(code: String, message: String) -> Self {
        Self { code, message }
    }
}

impl From<ProjectError> for CommandError {
    fn from(error: ProjectError) -> Self {
        let code = match &error {
            ProjectError::InvalidName => "invalid_name",
            ProjectError::AlreadyExists(_) => "already_exists",
            ProjectError::NotFound(_) => "not_found",
            ProjectError::NotAProject(_) => "not_a_project",
            ProjectError::InsideOtherRepository { .. } => "inside_other_repository",
            ProjectError::DirtyWorkingTree => "dirty_working_tree",
            ProjectError::CommitNotFound(_) => "commit_not_found",
            ProjectError::FirstCommit => "first_commit",
            ProjectError::MergeCommit => "merge_commit",
            ProjectError::RevertConflict(_) => "revert_conflict",
            ProjectError::EmptyHistory => "empty_history",
            ProjectError::BadRegistry(_) => "bad_registry",
            ProjectError::BadSettings(_) => "bad_settings",
            ProjectError::BadRemoteUrl => "bad_remote_url",
            ProjectError::NoRemote => "no_remote",
            ProjectError::RemoteAuth => "remote_auth",
            ProjectError::RemoteUnreachable(_) => "remote_unreachable",
            ProjectError::RemoteRejected(_) => "remote_rejected",
            ProjectError::Diverged => "diverged",
            ProjectError::Git(_) => "git",
            ProjectError::Io(_) => "io",
        };
        Self::new(code, error)
    }
}

impl From<VaultError> for CommandError {
    fn from(error: VaultError) -> Self {
        let code = match &error {
            VaultError::InvalidKey => "invalid_key",
            VaultError::Unavailable(_) => "vault_unavailable",
            VaultError::Store(_) => "vault",
        };
        Self::new(code, error)
    }
}

pub type Result<T> = std::result::Result<T, CommandError>;

/// Builds that went live, kept per project for rollbacks.
const KEEP_LIVE_BUILDS: usize = 5;

/// The error code the app shows for a failed publish.
fn publish_error(error: PublishError) -> CommandError {
    let code = match &error {
        PublishError::ConfirmationMismatch => "not_confirmed",
        PublishError::KeyRejected => "key_rejected",
        PublishError::NotAllowed(_) => "publish_not_allowed",
        PublishError::NotFound => "publish_not_found",
        PublishError::Busy(_) => "publish_busy",
        PublishError::Unavailable { .. } => "publish_unavailable",
        PublishError::Http(_) => "network",
        _ => "publish_refused",
    };
    CommandError::new(code, error)
}

/// How many recent tool replies are kept for repeated call ids.
const RECENT_REPLIES: usize = 256;

/// One row of the project list.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ProjectRow {
    pub name: String,
    pub path: PathBuf,
    /// False when the folder was moved or deleted.
    pub exists: bool,
    pub last_commit: Option<CommitSummary>,
    pub uncommitted: usize,
}

/// Whether the creator is signed in to Roblox, without the session.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct RobloxStatus {
    pub signed_in: bool,
    pub account: Option<pilotblox_roblox::RobloxAccount>,
    /// Roblox ended the session (signed out elsewhere, or expired).
    pub ended: bool,
}

/// Errors of the signed-in steps: the session never appears in them.
fn roblox_error(error: pilotblox_roblox::SessionError) -> CommandError {
    use pilotblox_roblox::SessionError as E;
    match error {
        E::SignedOut => CommandError::new("roblox_signed_out", error),
        E::Invalid => CommandError::new("roblox_signed_out", error),
        E::Network(_) => CommandError::new("network", error),
        // Too many experiences made public lately: Roblox's limit, not the questionnaire.
        E::Failed {
            what: "Make the experience public",
            status: 429,
            ..
        } => CommandError::new("roblox_public_limit", error),
        E::Failed {
            what: "Make the experience public",
            ..
        } => CommandError::new("roblox_public_failed", error),
        E::Failed { .. } | E::Unexpected(_) => CommandError::new("roblox_failed", error),
    }
}

/// Whether a key is saved, without the key.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct KeyStatus {
    pub saved: bool,
    /// Last 4 characters, to tell keys apart.
    pub hint: Option<String>,
}

/// The same tool call, naming the game it acts on (a run on the creator's
/// own AI account knows its game; the call from its program does not).
pub fn with_project(raw: &str, project: &str) -> String {
    match serde_json::from_str::<serde_json::Value>(raw) {
        Ok(serde_json::Value::Object(mut call)) => {
            call.insert(
                "project".into(),
                serde_json::Value::String(project.to_owned()),
            );
            serde_json::Value::Object(call).to_string()
        }
        _ => raw.to_owned(),
    }
}

/// The answers to the questions the chosen options lead to, from the first
/// ones: an answer to a question off that path is dropped (Roblox refuses the
/// whole questionnaire with it).
pub fn reachable_answers(
    questions: &serde_json::Value,
    answers: &serde_json::Value,
) -> serde_json::Value {
    let Some(given) = answers.as_object() else {
        return answers.clone();
    };
    let by_id: std::collections::HashMap<&str, &serde_json::Value> = questions
        .get("questions")
        .and_then(serde_json::Value::as_array)
        .map(|list| {
            list.iter()
                .filter_map(|q| Some((q.get("id")?.as_str()?, q)))
                .collect()
        })
        .unwrap_or_default();
    let mut todo: Vec<String> = questions
        .get("first")
        .and_then(serde_json::Value::as_array)
        .map(|f| {
            f.iter()
                .filter_map(|v| v.as_str().map(str::to_owned))
                .collect()
        })
        .unwrap_or_default();
    let mut kept = serde_json::Map::new();
    while let Some(id) = todo.pop() {
        if kept.contains_key(&id) {
            continue;
        }
        let Some(answer) = given.get(&id) else {
            continue;
        };
        kept.insert(id.clone(), answer.clone());
        let picked: Vec<&str> = match answer {
            serde_json::Value::Array(list) => {
                list.iter().filter_map(serde_json::Value::as_str).collect()
            }
            other => other.as_str().into_iter().collect(),
        };
        let options = by_id
            .get(id.as_str())
            .and_then(|q| q.get("options"))
            .and_then(serde_json::Value::as_array);
        for option in options.into_iter().flatten() {
            if option
                .get("id")
                .and_then(serde_json::Value::as_str)
                .is_some_and(|o| picked.contains(&o))
            {
                for next in option
                    .get("followUps")
                    .and_then(serde_json::Value::as_array)
                    .into_iter()
                    .flatten()
                {
                    if let Some(next) = next.as_str() {
                        todo.push(next.to_owned());
                    }
                }
            }
        }
    }
    serde_json::Value::Object(kept)
}

#[cfg(test)]
mod questionnaire_tests {
    use super::reachable_answers;
    use serde_json::json;

    /// An answer to a question no chosen option leads to is dropped; the path's answers stay.
    #[test]
    fn answers_off_the_chosen_path_are_dropped() {
        let questions = json!({
            "first": ["q1"],
            "questions": [
                { "id": "q1", "type": "RadioButtonQuestion", "options": [
                    { "id": "yes", "followUps": ["q2"] }, { "id": "no", "followUps": ["q3"] } ] },
                { "id": "q2", "type": "CheckBoxQuestion", "options": [ { "id": "a", "followUps": [] }, { "id": "b", "followUps": [] } ] },
                { "id": "q3", "type": "RadioButtonQuestion", "options": [ { "id": "x", "followUps": [] } ] }
            ]
        });
        let answers = json!({ "q1": "yes", "q2": ["a", "b"], "q3": "x" });
        assert_eq!(
            reachable_answers(&questions, &answers),
            json!({ "q1": "yes", "q2": ["a", "b"] })
        );
    }
}

pub struct Backend<S: SecretStore> {
    account: crate::account::Account,
    approvals: crate::approvals::Approvals,
    /// Recent replies by call id: a call the server sends again after a
    /// dropped connection is answered from here, never run twice.
    recent_replies: std::sync::Mutex<std::collections::VecDeque<(String, String)>>,
    /// The project the agent's tools act on (a listed one), if any.
    agent_project: std::sync::Mutex<Option<PathBuf>>,
    registry_file: PathBuf,
    vault: Vault<S>,
    /// The `pilotblox-toolchain` binary that runs Luau tests.
    toolchain_exe: PathBuf,
    /// The last license token from the server and the latest time seen (F4.6).
    license_file: PathBuf,
    /// The checked license, if any: without the agent the app is a reader.
    license: std::sync::Mutex<Option<crate::license::License>>,
    license_key: Vec<u8>,
}

/// What the app shows about its license.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct LicenseStatus {
    /// `full` with the agent; `reader` otherwise.
    pub mode: &'static str,
    pub plan: Option<String>,
    pub features: Vec<String>,
    pub expires_at: Option<u64>,
    /// Why the app is a reader: `signed_out`, `no_plan`, `expired`, `invalid`.
    pub reason: Option<String>,
    /// The server could not be reached; the stored license was used.
    pub offline: bool,
}

#[derive(Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct StoredLicense {
    token: String,
    /// The latest clock time seen, so setting the clock back does not extend the license.
    last_seen: u64,
}

fn studio_error(error: crate::studio::StudioError) -> CommandError {
    CommandError::new(error.code, error.message)
}

/// Vault entry of the access token for the creator's git repositories.
const GIT_TOKEN: &str = "git-token";

/// Last 4 characters, to tell tokens apart without showing them.
fn hint_of(secret: &str) -> String {
    let chars: Vec<char> = secret.chars().collect();
    let tail: String = chars[chars.len().saturating_sub(4)..].iter().collect();
    format!("…{tail}")
}

fn now() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| i64::try_from(d.as_secs()).unwrap_or(i64::MAX))
        .unwrap_or_default()
}

impl<S: SecretStore> Backend<S> {
    pub fn new(data_dir: &Path, store: S, toolchain_exe: PathBuf) -> Self {
        Self {
            account: crate::account::Account::new(crate::account::server_url()),
            agent_project: std::sync::Mutex::new(None),
            approvals: crate::approvals::Approvals::default(),
            recent_replies: std::sync::Mutex::new(std::collections::VecDeque::new()),
            registry_file: data_dir.join("projects.json"),
            vault: Vault::new(store),
            toolchain_exe,
            license_file: data_dir.join("license.json"),
            license: std::sync::Mutex::new(None),
            license_key: crate::license::public_key(),
        }
    }

    /// Asks the server for a fresh license (when signed in and online), then
    /// checks the stored one. Without a valid license with the agent the app
    /// is a reader.
    pub fn license_status(&self, transport: &dyn Transport) -> LicenseStatus {
        let device = self.account.device_id(&self.vault);
        let mut stored: StoredLicense = std::fs::read_to_string(&self.license_file)
            .ok()
            .and_then(|text| serde_json::from_str(&text).ok())
            .unwrap_or_default();
        let mut offline = false;
        if device.is_some() {
            match self.account.authed(
                transport,
                &self.vault,
                pilotblox_roblox::http::Method::Post,
                "/license",
                None,
            ) {
                Ok(answer) => {
                    if let Some(token) = answer.get("token").and_then(|t| t.as_str()) {
                        stored.token = token.to_owned();
                    }
                }
                Err(error) => offline = error.code == "offline",
            }
        }
        let clock = u64::try_from(now()).unwrap_or_default();
        stored.last_seen = stored.last_seen.max(clock);
        if let Ok(text) = serde_json::to_string(&stored) {
            let _ = std::fs::write(&self.license_file, text);
        }
        let checked = match device.as_deref() {
            None => Err("signed_out"),
            Some(_) if stored.token.is_empty() => Err("invalid"),
            Some(device) => crate::license::verify(
                &stored.token,
                &self.license_key,
                device,
                crate::account::machine_hash().as_deref(),
                stored.last_seen,
            )
            .map_err(|e| {
                if e == crate::license::LicenseError::Expired {
                    "expired"
                } else {
                    "invalid"
                }
            }),
        };
        let status = license_view(checked.as_ref().map_err(|r| *r), offline);
        if let Ok(mut slot) = self.license.lock() {
            *slot = checked.ok();
        }
        status
    }

    /// Roblox actions need a license with the agent (the app is a reader otherwise).
    fn require_full(&self) -> Result<()> {
        let clock = u64::try_from(now()).unwrap_or_default();
        let full = self
            .license
            .lock()
            .map(|slot| {
                slot.as_ref()
                    .is_some_and(|l| l.has("agent") && clock < l.exp)
            })
            .unwrap_or(false);
        if full {
            Ok(())
        } else {
            Err(CommandError::new(
                "reader_mode",
                "this needs an active plan; the app is in reader mode",
            ))
        }
    }

    #[cfg(test)]
    pub(crate) fn set_license(&self, license: Option<crate::license::License>) {
        *self.license.lock().unwrap() = license;
    }

    fn registry(&self) -> Result<Registry> {
        Ok(Registry::load(&self.registry_file)?)
    }

    /// The listed project whose folder is `path`, or an error. Paths are
    /// compared after resolving them, so `C:\a\..\a` matches `C:\a`.
    fn listed(&self, path: &Path) -> Result<PathBuf> {
        let wanted = path.canonicalize().map_err(|_| {
            CommandError::new("not_listed", "this folder is not in your project list")
        })?;
        let registry = self.registry()?;
        registry
            .entries()
            .iter()
            .find(|entry| entry.path.canonicalize().is_ok_and(|p| p == wanted))
            .map(|entry| entry.path.clone())
            .ok_or_else(|| {
                CommandError::new("not_listed", "this folder is not in your project list")
            })
    }

    fn repo(&self, path: &Path) -> Result<Repo> {
        let root = self.listed(path)?;
        Repo::open(&root)?
            .ok_or_else(|| CommandError::new("no_repository", "this project has no git history"))
    }

    fn remember(&self, info: &ProjectInfo) -> Result<()> {
        let mut registry = self.registry()?;
        registry.add(RegistryEntry {
            name: info.name.clone(),
            path: info.path.clone(),
            added_at: now(),
        });
        Ok(registry.save(&self.registry_file)?)
    }

    pub fn list_projects(&self) -> Result<Vec<ProjectRow>> {
        let registry = self.registry()?;
        let mut rows = Vec::new();
        for entry in registry.entries() {
            let repo = if entry.path.is_dir() {
                Repo::open(&entry.path).ok().flatten()
            } else {
                None
            };
            let (last_commit, uncommitted) = match &repo {
                Some(repo) => (
                    repo.history(1).ok().and_then(|h| h.into_iter().next()),
                    repo.working_changes().map(|c| c.len()).unwrap_or_default(),
                ),
                None => (None, 0),
            };
            rows.push(ProjectRow {
                name: entry.name.clone(),
                path: entry.path.clone(),
                exists: repo.is_some(),
                last_commit,
                uncommitted,
            });
        }
        Ok(rows)
    }

    pub fn create_project(&self, parent: &Path, name: &str) -> Result<ProjectInfo> {
        let info = pilotblox_projects::create_project(parent, name)?;
        self.remember(&info)?;
        Ok(info)
    }

    pub fn add_project(&self, path: &Path) -> Result<ProjectInfo> {
        let info = pilotblox_projects::open_project(path)?;
        self.remember(&info)?;
        Ok(info)
    }

    /// Removes a project from the list; its folder is left untouched.
    pub fn forget_project(&self, path: &Path) -> Result<bool> {
        // The list keeps resolved paths; a folder that still exists is
        // matched the same way, a deleted one by its listed text.
        let listed = self.listed(path).unwrap_or_else(|_| path.to_path_buf());
        let mut registry = self.registry()?;
        let removed = registry.remove(&listed);
        registry.save(&self.registry_file)?;
        Ok(removed)
    }

    pub fn history(&self, path: &Path, limit: usize) -> Result<Vec<CommitSummary>> {
        Ok(self.repo(path)?.history(limit.min(500))?)
    }

    pub fn commit_diff(&self, path: &Path, id: &str) -> Result<CommitDiff> {
        Ok(self.repo(path)?.diff_commit(id)?)
    }

    pub fn working_changes(&self, path: &Path) -> Result<Vec<WorkingChange>> {
        Ok(self.repo(path)?.working_changes()?)
    }

    pub fn commit_changes(&self, path: &Path, message: &str) -> Result<Option<CommitSummary>> {
        let message = message.trim();
        if message.is_empty() {
            return Err(CommandError::new(
                "empty_message",
                "write a short description of the change",
            ));
        }
        Ok(self.repo(path)?.commit_all(message)?)
    }

    /// The project folder, checked once, for the code screen's file commands.
    fn root(&self, path: &Path) -> Result<pilotblox_core::project::ProjectRoot> {
        pilotblox_core::project::ProjectRoot::new(&self.listed(path)?)
            .map_err(|e| CommandError::new("not_listed", e))
    }

    pub fn project_files(&self, path: &Path) -> Result<FileList> {
        Ok(pilotblox_projects::list_files(&self.listed(path)?)?)
    }

    pub fn read_project_file(&self, path: &Path, file: &str) -> Result<FileText> {
        let real = self
            .root(path)?
            .resolve_existing(file)
            .map_err(|e| CommandError::new("invalid_path", e))?;
        Ok(pilotblox_projects::read_file(&real, file)?)
    }

    /// Saves the editor's text. `expected` is the fingerprint the editor
    /// loaded (`None` for a new file): if the file changed on disk since,
    /// nothing is written, so a change by the agent is never lost.
    pub fn write_project_file(
        &self,
        path: &Path,
        file: &str,
        text: &str,
        expected: Option<&str>,
    ) -> Result<FileText> {
        if text.len() as u64 > pilotblox_projects::MAX_TEXT_BYTES {
            return Err(CommandError::new("too_large", "the file is over 1 MB"));
        }
        let root = self.root(path)?;
        let target = root
            .resolve_for_write(file)
            .map_err(|e| CommandError::new("invalid_path", e))?;
        root.check_writable(&target, file)
            .map_err(|e| CommandError::new("protected_file", e))?;
        let current = match std::fs::read(&target) {
            Ok(bytes) => Some(pilotblox_projects::fingerprint(&bytes)?),
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => None,
            Err(error) => return Err(ProjectError::from(error).into()),
        };
        if current.as_deref() != expected {
            return Err(CommandError::new(
                "file_changed",
                "the file changed on disk since it was opened",
            ));
        }
        if let Some(parent) = target.parent() {
            std::fs::create_dir_all(parent).map_err(ProjectError::from)?;
        }
        // Write next to the file, then rename: a crash never leaves half a file.
        let temp = target.with_extension("pilotblox-tmp");
        std::fs::write(&temp, text).map_err(ProjectError::from)?;
        if let Err(error) = std::fs::rename(&temp, &target) {
            let _ = std::fs::remove_file(&temp);
            return Err(ProjectError::from(error).into());
        }
        Ok(pilotblox_projects::read_file(&target, file)?)
    }

    /// A project-relative path in git's form (`/`), checked.
    fn git_path(file: &str) -> Result<String> {
        Ok(pilotblox_core::project::check_relative(file)
            .map_err(|e| CommandError::new("invalid_path", e))?
            .to_string_lossy()
            .replace('\\', "/"))
    }

    /// The file's text in the last commit, for the side-by-side diff.
    pub fn head_file(&self, path: &Path, file: &str) -> Result<Option<String>> {
        let bytes = self.repo(path)?.file_at_head(&Self::git_path(file)?)?;
        Ok(bytes.and_then(|b| pilotblox_projects::files_as_text(&b)))
    }

    pub fn working_diff(&self, path: &Path) -> Result<Vec<FileChange>> {
        Ok(self.repo(path)?.working_diff()?)
    }

    /// Puts one file back as it was in the last commit.
    pub fn discard_change(&self, path: &Path, file: &str) -> Result<()> {
        let real = self
            .root(path)?
            .resolve_for_write(file)
            .map_err(|e| CommandError::new("invalid_path", e))?;
        Ok(self.repo(path)?.discard(&Self::git_path(file)?, &real)?)
    }

    pub fn repo_remote(&self, path: &Path) -> Result<RemoteStatus> {
        self.repo(path)?;
        Ok(pilotblox_projects::remote::status(&self.listed(path)?)?)
    }

    pub fn set_repo_remote(
        &self,
        path: &Path,
        url: Option<&str>,
        auto_sync: bool,
    ) -> Result<RemoteStatus> {
        self.repo(path)?;
        let url = url.map(str::trim).filter(|u| !u.is_empty());
        Ok(pilotblox_projects::remote::configure(
            &self.listed(path)?,
            url,
            auto_sync,
        )?)
    }

    /// Syncs with the creator's repository. With `auto`, only when the
    /// creator turned automatic sync on and there are saved changes to send.
    pub fn sync_repo(&self, path: &Path, auto: bool) -> Result<Option<SyncReport>> {
        let root = self.listed(path)?;
        self.repo(path)?;
        if auto {
            let status = pilotblox_projects::remote::status(&root)?;
            if status.url.is_none() || !status.auto_sync || status.ahead == 0 {
                return Ok(None);
            }
        }
        let token = self.vault.read_secret(GIT_TOKEN)?;
        Ok(Some(pilotblox_projects::remote::sync(
            &root,
            token.as_deref().map(String::as_str),
        )?))
    }

    /// Creates the game's private repository on GitHub with the creator's
    /// token, sets it as the project's remote (automatic sync on) and sends
    /// the first commit. Only when the creator asked for it, at creation.
    pub fn create_github_repo(
        &self,
        transport: &dyn Transport,
        path: &Path,
    ) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        self.repo(path)?;
        let token = self.vault.read_secret(GIT_TOKEN)?.ok_or_else(|| {
            CommandError::new("no_git_token", "save your GitHub access token first")
        })?;
        let name = root
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_default();
        let made = crate::github::create_repo(transport, &token, &name, true)?;
        pilotblox_projects::remote::configure(&root, Some(&made.clone_url), true)?;
        // The repository exists even if the first push fails: the code screen can sync it later.
        let pushed = pilotblox_projects::remote::sync(&root, Some(token.as_str())).is_ok();
        Ok(serde_json::json!({ "repo": made, "pushed": pushed }))
    }

    pub fn git_token_status(&self) -> Result<KeyStatus> {
        let token = self.vault.read_secret(GIT_TOKEN)?;
        Ok(KeyStatus {
            saved: token.is_some(),
            hint: token.map(|t| hint_of(&t)),
        })
    }

    /// The access token for the creator's repositories, kept in the system vault.
    pub fn save_git_token(&self, pasted: &str) -> Result<KeyStatus> {
        let token = pasted.trim();
        let valid =
            (20..=255).contains(&token.len()) && token.chars().all(|c| c.is_ascii_graphic());
        if !valid {
            return Err(CommandError::new(
                "invalid_git_token",
                "that does not look like an access token",
            ));
        }
        self.vault.write_secret(GIT_TOKEN, token)?;
        Ok(KeyStatus {
            saved: true,
            hint: Some(hint_of(token)),
        })
    }

    pub fn forget_git_token(&self) -> Result<KeyStatus> {
        self.vault.forget_secret(GIT_TOKEN)?;
        Ok(KeyStatus {
            saved: false,
            hint: None,
        })
    }

    /// An icon or thumbnail made by PilotBlox's server (charged from the
    /// credits). The PNG comes back as base64; nothing is saved yet.
    pub fn new_image(
        &self,
        transport: &dyn Transport,
        kind: &str,
        title: &str,
        about: &str,
        scene: &str,
    ) -> Result<serde_json::Value> {
        if kind != "icon" && kind != "thumbnail" {
            return Err(CommandError::new("invalid_image", "icon or thumbnail"));
        }
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/images",
            Some(
                serde_json::json!({ "kind": kind, "title": title, "about": about, "scene": scene }),
            ),
        )
    }

    /// Saves a PNG the creator chose into the project's `assets/` folder.
    pub fn save_project_image(&self, path: &Path, file: &str, png_base64: &str) -> Result<String> {
        use base64::Engine as _;
        let relative = Self::git_path(file)?;
        let allowed = relative.starts_with("assets/")
            && relative.to_ascii_lowercase().ends_with(".png")
            && !relative[7..].contains('/');
        if !allowed {
            return Err(CommandError::new(
                "invalid_path",
                "images go straight into assets/, as .png",
            ));
        }
        let bytes = base64::engine::general_purpose::STANDARD
            .decode(png_base64.trim())
            .map_err(|_| CommandError::new("not_png", "the image is not a PNG"))?;
        if !bytes.starts_with(b"\x89PNG\r\n\x1a\n") {
            return Err(CommandError::new("not_png", "the image is not a PNG"));
        }
        if bytes.len() > 10 * 1024 * 1024 {
            return Err(CommandError::new("too_large", "the image is over 10 MB"));
        }
        let root = self.root(path)?;
        let target = root
            .resolve_for_write(&relative)
            .map_err(|e| CommandError::new("invalid_path", e))?;
        if let Some(parent) = target.parent() {
            std::fs::create_dir_all(parent).map_err(ProjectError::from)?;
        }
        std::fs::write(&target, bytes).map_err(ProjectError::from)?;
        Ok(relative)
    }

    /// The game's picture gallery: the images in `assets/`, newest first.
    pub fn project_images(&self, path: &Path) -> Result<Vec<crate::launch::GalleryImage>> {
        Ok(crate::launch::gallery(&self.root(path)?))
    }

    /// Deletes one gallery image (an image straight in `assets/`).
    pub fn delete_project_image(&self, path: &Path, file: &str) -> Result<()> {
        let root = self.root(path)?;
        crate::launch::delete_image(&root, file).map_err(|code| CommandError::new(code, file))
    }

    /// The experience's ids from a link the creator copied (public Roblox lookups).
    pub fn resolve_experience(
        &self,
        transport: &dyn Transport,
        link: &str,
    ) -> Result<crate::experience::Experience> {
        crate::experience::resolve(transport, link)
    }

    /// File with the Studio program the creator picked (when it is not in the default place).
    fn studio_path_file(&self) -> PathBuf {
        self.registry_file.with_file_name("studio-path")
    }

    fn custom_studio(&self) -> Option<PathBuf> {
        let text = std::fs::read_to_string(self.studio_path_file()).ok()?;
        let text = text.trim();
        (!text.is_empty()).then(|| PathBuf::from(text))
    }

    /// Where Studio is on this computer (`path` null when it was not found).
    pub fn studio_install(&self) -> serde_json::Value {
        let custom = self.custom_studio();
        let found = crate::studio::find_studio(custom.as_deref());
        serde_json::json!({
            "path": found.as_ref().map(|p| p.display().to_string()),
            "custom": custom.is_some() && found == custom,
        })
    }

    /// Sets (or, with `None`, forgets) the Studio program to open games with.
    pub fn set_studio_path(&self, path: Option<&Path>) -> Result<serde_json::Value> {
        match path {
            Some(path) => {
                if !crate::studio::is_studio_exe(path) {
                    return Err(CommandError::new(
                        "studio_not_found",
                        "pick RobloxStudioBeta.exe, Roblox Studio's program",
                    ));
                }
                std::fs::write(self.studio_path_file(), path.display().to_string())
                    .map_err(|e| CommandError::new("io", e.to_string()))?;
            }
            None => {
                let _ = std::fs::remove_file(self.studio_path_file());
            }
        }
        Ok(self.studio_install())
    }

    /// Opens Roblox Studio on its start screen.
    pub fn launch_studio(&self) -> Result<()> {
        let exe = crate::studio::find_studio(self.custom_studio().as_deref()).ok_or_else(|| {
            CommandError::new(
                "studio_not_found",
                "Roblox Studio was not found on this computer",
            )
        })?;
        crate::studio::open_studio(&exe).map_err(studio_error)
    }

    /// Opens this game's place in Roblox Studio.
    pub fn open_in_studio(&self, path: &Path) -> Result<serde_json::Value> {
        let settings = ProjectSettings::load(&self.listed(path)?)?;
        let (Some(universe_id), Some(place_id)) = (settings.universe_id, settings.place_id) else {
            return Err(CommandError::new(
                "no_ids",
                "set the experience and place ids first",
            ));
        };
        let exe = crate::studio::find_studio(self.custom_studio().as_deref()).ok_or_else(|| {
            CommandError::new(
                "studio_not_found",
                "Roblox Studio was not found on this computer",
            )
        })?;
        crate::studio::open_place(&exe, universe_id, place_id).map_err(studio_error)?;
        Ok(serde_json::json!({ "opened": true, "placeId": place_id }))
    }

    /// What the automatic clip session needs about a listed game: its folder,
    /// place, display name and page description (from `page.json`, if any).
    pub fn showcase_target(&self, path: &Path) -> Result<crate::showcase::Target> {
        let root = self.listed(path)?;
        let settings = ProjectSettings::load(&root)?;
        let page: serde_json::Value = std::fs::read_to_string(root.join("page.json"))
            .ok()
            .and_then(|text| serde_json::from_str(&text).ok())
            .unwrap_or_default();
        let folder = root
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_default();
        let name = page
            .get("name")
            .and_then(serde_json::Value::as_str)
            .map(|n| n.split(':').next().unwrap_or(n).trim().to_owned())
            .filter(|n| !n.is_empty())
            .unwrap_or(folder);
        let description = page
            .get("description")
            .and_then(serde_json::Value::as_str)
            .unwrap_or_default()
            .chars()
            .take(1200)
            .collect();
        Ok(crate::showcase::Target {
            root,
            place_id: settings.place_id,
            has_ids: settings.universe_id.is_some() && settings.place_id.is_some(),
            name,
            description,
        })
    }

    fn studio_place(&self, path: &Path) -> Result<Option<u64>> {
        Ok(ProjectSettings::load(&self.listed(path)?)?.place_id)
    }

    /// Whether this game is open in Roblox Studio (the creator's own play test).
    pub fn studio_status(&self, path: &Path) -> Result<serde_json::Value> {
        crate::studio::state(self.studio_place(path)?).map_err(studio_error)
    }

    pub fn studio_play(&self, path: &Path, start: bool) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        let place = ProjectSettings::load(&root)?.place_id;
        crate::studio::play(place, start, Some(&root)).map_err(studio_error)
    }

    pub fn studio_output(&self, path: &Path) -> Result<serde_json::Value> {
        crate::studio::output(self.studio_place(path)?).map_err(studio_error)
    }

    pub fn revert_commit(&self, path: &Path, id: &str) -> Result<CommitSummary> {
        Ok(self.repo(path)?.revert(id)?)
    }

    /// Build, format check, lint and tests, in that order. The place goes
    /// to `<project>/build/` (ignored by git).
    pub fn run_checks(&self, path: &Path) -> Result<Vec<StepReport>> {
        let root = self.listed(path)?;
        let folder = root
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_else(|| "place".to_owned());
        let place = root.join("build").join(format!("{folder}.rbxl"));
        if let Some(dir) = place.parent() {
            std::fs::create_dir_all(dir).map_err(|e| CommandError::new("io", e))?;
        }
        Ok(vec![
            check_build(&root, &place),
            check_format(&root, false),
            check_lint(&root),
            check_tests(&self.toolchain_exe, &root, Duration::from_secs(120)),
        ])
    }

    pub fn project_settings(&self, path: &Path) -> Result<ProjectSettings> {
        Ok(ProjectSettings::load(&self.listed(path)?)?)
    }

    /// Saves the Roblox ids. The ads ceiling has its own command and is kept
    /// as it was (the Roblox card sends only the ids).
    pub fn save_project_settings(
        &self,
        path: &Path,
        settings: ProjectSettings,
    ) -> Result<ProjectSettings> {
        let root = self.listed(path)?;
        let current = ProjectSettings::load(&root)?;
        // The ids form sets the experience and place; the rest keeps what the file has.
        let merged = ProjectSettings {
            ads_daily_ceiling_cents: current.ads_daily_ceiling_cents,
            idea_id: current.idea_id,
            audience: current.audience,
            ..settings
        };
        merged.save(&root)?;
        Self::commit_settings(&root, "Connect the game to its Roblox experience");
        Ok(merged)
    }

    /// Commits `pilotblox.json` alone after the app changed it, so the
    /// creator does not see the app's own setting as an unsaved change. A
    /// failure only leaves the file uncommitted.
    fn commit_settings(root: &Path, message: &str) {
        if let Ok(Some(repo)) = pilotblox_projects::Repo::open(root) {
            let _ = repo.commit_paths(&[pilotblox_projects::SETTINGS_FILE], message);
        }
    }

    /// Records in the game's own `pilotblox.json` the idea it was made from.
    pub fn link_idea(&self, path: &Path, idea_id: &str) -> Result<ProjectSettings> {
        if !pilotblox_projects::valid_idea_id(idea_id) {
            return Err(CommandError::new("bad_input", "not an idea id"));
        }
        let root = self.listed(path)?;
        let mut settings = ProjectSettings::load(&root)?;
        settings.idea_id = Some(idea_id.to_owned());
        settings.save(&root)?;
        Self::commit_settings(&root, "Link the game to its idea");
        Ok(settings)
    }

    /// The players the creator wants for this game (ages and a note), or none when empty.
    pub fn set_project_audience(&self, path: &Path, audience: &str) -> Result<ProjectSettings> {
        let audience: String = audience.split_whitespace().collect::<Vec<_>>().join(" ");
        if audience.chars().count() > 200 {
            return Err(CommandError::new(
                "bad_input",
                "the players' description has more than 200 characters",
            ));
        }
        let root = self.listed(path)?;
        let mut settings = ProjectSettings::load(&root)?;
        settings.audience = (!audience.is_empty()).then_some(audience);
        settings.save(&root)?;
        Self::commit_settings(&root, "Set the players the game is for");
        Ok(settings)
    }

    /// Ads (F5.7): the game's daily ceiling, campaigns and whether the key can advertise it.
    pub fn ads_overview(
        &self,
        path: &Path,
        transport: &dyn Transport,
    ) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        self.require_full()?;
        let settings = ProjectSettings::load(&root)?;
        let ceiling = f64::from(settings.ads_daily_ceiling_cents.unwrap_or(0)) / 100.0;
        let Some(universe) = settings.universe_id else {
            return Ok(
                serde_json::json!({ "ceilingUsd": ceiling, "campaigns": [], "problem": "no_ids" }),
            );
        };
        let Some(key) = self.vault.open_cloud_key()? else {
            return Ok(
                serde_json::json!({ "ceilingUsd": ceiling, "campaigns": [], "problem": "no_key" }),
            );
        };
        match pilotblox_roblox::ads::list_campaigns(transport, &key, universe) {
            Ok(campaigns) => Ok(
                serde_json::json!({ "ceilingUsd": ceiling, "campaigns": campaigns, "problem": null }),
            ),
            Err(pilotblox_roblox::AdsError::Forbidden) => Ok(
                serde_json::json!({ "ceilingUsd": ceiling, "campaigns": [], "problem": "forbidden" }),
            ),
            Err(e) => Err(CommandError::new("ads_failed", e)),
        }
    }

    /// The most a campaign of this game may spend a day (the creator's choice, in dollars).
    pub fn ads_set_ceiling(&self, path: &Path, ceiling_usd: f64) -> Result<f64> {
        let root = self.listed(path)?;
        if !(0.0..=10_000.0).contains(&ceiling_usd) {
            return Err(CommandError::new(
                "bad_ceiling",
                "choose between 0 and 10000 dollars a day",
            ));
        }
        let mut settings = ProjectSettings::load(&root)?;
        settings.ads_daily_ceiling_cents = Some((ceiling_usd * 100.0).round() as u32);
        settings.save(&root)?;
        Self::commit_settings(&root, "Set the daily ad ceiling");
        Ok(f64::from(settings.ads_daily_ceiling_cents.unwrap_or(0)) / 100.0)
    }

    fn ads_context(&self, path: &Path) -> Result<(u64, f64, pilotblox_roblox::OpenCloudKey)> {
        let root = self.listed(path)?;
        self.require_full()?;
        let settings = ProjectSettings::load(&root)?;
        let universe = settings
            .universe_id
            .ok_or_else(|| CommandError::new("no_ids", "set the experience id first"))?;
        let key = self
            .vault
            .open_cloud_key()?
            .ok_or_else(|| CommandError::new("no_key", "save an Open Cloud key first"))?;
        Ok((
            universe,
            f64::from(settings.ads_daily_ceiling_cents.unwrap_or(0)) / 100.0,
            key,
        ))
    }

    /// Creates a campaign the creator confirmed on screen, paused, within the ceiling.
    #[allow(clippy::too_many_arguments)]
    pub fn ads_create(
        &self,
        path: &Path,
        name: &str,
        daily_budget_usd: f64,
        days: u32,
        creative_asset_ids: Vec<u64>,
        start_time: &str,
        payment_type: &str,
        transport: &dyn Transport,
    ) -> Result<pilotblox_roblox::Campaign> {
        let (universe, ceiling, key) = self.ads_context(path)?;
        if !matches!(payment_type, "ADS_CREDIT" | "CREDIT_CARD") {
            return Err(CommandError::new(
                "bad_campaign",
                "pay with ad credit or card",
            ));
        }
        let draft = pilotblox_roblox::CampaignDraft {
            universe_id: universe,
            name: name.trim().chars().take(100).collect(),
            daily_budget_usd,
            days: days.clamp(1, 365),
            creative_asset_ids,
            start_time: start_time.to_owned(),
            payment_type: payment_type.to_owned(),
        };
        let confirmation = pilotblox_roblox::AdsConfirmation::confirmed_for(&draft);
        let idempotency = format!("pilotblox-{}-{}", universe, now());
        pilotblox_roblox::ads::create_campaign(
            transport,
            &key,
            &draft,
            &confirmation,
            ceiling,
            &idempotency,
            true,
        )
        .map_err(|e| CommandError::new("ads_failed", e))
    }

    /// Pauses or resumes one of the game's campaigns.
    pub fn ads_set_status(
        &self,
        path: &Path,
        campaign_id: &str,
        active: bool,
        transport: &dyn Transport,
    ) -> Result<pilotblox_roblox::Campaign> {
        let (_, _, key) = self.ads_context(path)?;
        pilotblox_roblox::ads::set_status(transport, &key, campaign_id, active)
            .map_err(|e| CommandError::new("ads_failed", e))
    }

    /// Changes a campaign's daily budget, within the ceiling.
    pub fn ads_set_budget(
        &self,
        path: &Path,
        campaign_id: &str,
        daily_budget_usd: f64,
        transport: &dyn Transport,
    ) -> Result<pilotblox_roblox::Campaign> {
        let (_, ceiling, key) = self.ads_context(path)?;
        pilotblox_roblox::ads::set_daily_budget(
            transport,
            &key,
            campaign_id,
            daily_budget_usd,
            ceiling,
        )
        .map_err(|e| CommandError::new("ads_failed", e))
    }

    /// Builds the place and publishes it. A live version needs
    /// `confirmed_place` equal to the project's place id: the confirmation
    /// screen sends the id it showed the creator.
    pub fn publish(
        &self,
        path: &Path,
        live: bool,
        confirmed_place: Option<u64>,
        transport: &dyn Transport,
        sleep: &dyn Fn(Duration),
    ) -> Result<Published> {
        let root = self.listed(path)?;
        self.require_full()?;
        let settings = ProjectSettings::load(&root)?;
        let (Some(universe_id), Some(place_id)) = (settings.universe_id, settings.place_id) else {
            return Err(CommandError::new(
                "no_ids",
                "set the experience and place ids first",
            ));
        };
        let mode = match (live, confirmed_place) {
            (false, _) => PublishMode::Saved,
            (true, Some(confirmed)) => {
                PublishMode::Live(LiveConfirmation::confirmed_for(confirmed))
            }
            (true, None) => {
                return Err(CommandError::new(
                    "not_confirmed",
                    "publishing live needs your confirmation",
                ));
            }
        };
        let key = self
            .vault
            .open_cloud_key()?
            .ok_or_else(|| CommandError::new("no_key", "save an Open Cloud key first"))?;

        let folder = root
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_else(|| "place".to_owned());
        let place = root.join("build").join(format!("{folder}.rbxl"));
        if let Some(dir) = place.parent() {
            std::fs::create_dir_all(dir).map_err(|e| CommandError::new("io", e))?;
        }
        let built = check_build(&root, &place);
        if built.outcome != pilotblox_toolchain::checks::Outcome::Passed {
            let detail = built
                .diagnostics
                .first()
                .map(|d| d.message.clone())
                .unwrap_or_default();
            return Err(CommandError::new("build_failed", detail));
        }
        let target = PlaceTarget {
            universe_id,
            place_id,
        };
        let done = publish_place(
            transport,
            &key,
            target,
            mode,
            &place,
            &pilotblox_roblox::publish::RETRY_WAITS,
            sleep,
        )
        .map_err(publish_error)?;
        if done.live {
            self.keep_live_build(&root, &place, done.version_number);
        }
        Ok(done)
    }

    /// Where PilotBlox keeps the builds that went live for a project (app data,
    /// never inside the project): `live/<project id>/v<version>.rbxl`.
    fn live_dir(&self, root: &Path) -> PathBuf {
        self.registry_file
            .parent()
            .unwrap_or_else(|| Path::new("."))
            .join("live")
            .join(Self::project_id(root))
    }

    /// Copies a build that just went live, keeping the newest `KEEP_LIVE_BUILDS`.
    /// A failure here never fails the publish: it only means no rollback to it.
    fn keep_live_build(&self, root: &Path, place: &Path, version: u64) {
        let dir = self.live_dir(root);
        if std::fs::create_dir_all(&dir).is_err()
            || std::fs::copy(place, dir.join(format!("v{version}.rbxl"))).is_err()
        {
            return;
        }
        let mut versions: Vec<u64> = std::fs::read_dir(&dir)
            .map(|entries| {
                entries
                    .filter_map(|e| e.ok())
                    .filter_map(|e| {
                        let name = e.file_name().to_string_lossy().into_owned();
                        name.strip_prefix('v')?.strip_suffix(".rbxl")?.parse().ok()
                    })
                    .collect()
            })
            .unwrap_or_default();
        versions.sort_unstable_by(|a, b| b.cmp(a));
        for old in versions.iter().skip(KEEP_LIVE_BUILDS) {
            let _ = std::fs::remove_file(dir.join(format!("v{old}.rbxl")));
        }
    }

    /// Puts a build that was live before back live (post-publish watch, gap
    /// 6), after the creator's approval like any live publish.
    fn rollback_with_approval(
        &self,
        root: &Path,
        input: &serde_json::Value,
        transport: &dyn Transport,
        wait: Duration,
        sleep: &dyn Fn(Duration),
    ) -> Result<serde_json::Value> {
        let version = input
            .get("version")
            .and_then(serde_json::Value::as_u64)
            .ok_or_else(|| CommandError::new("bad_input", "version is required"))?;
        let file = self.live_dir(root).join(format!("v{version}.rbxl"));
        if !file.is_file() {
            return Err(CommandError::new(
                "no_build",
                format!("PilotBlox has no copy of version {version} on this computer"),
            ));
        }
        let settings = ProjectSettings::load(root)?;
        let (Some(universe_id), Some(place_id)) = (settings.universe_id, settings.place_id) else {
            return Err(CommandError::new(
                "no_ids",
                "the project has no Roblox experience and place ids yet",
            ));
        };
        let reason = input
            .get("reason")
            .and_then(serde_json::Value::as_str)
            .unwrap_or("the new version looks worse");
        let details = vec![
            format!("Experience {universe_id}, place {place_id}"),
            format!(
                "LIVE: put version {version} back for players (PilotBlox's copy of that build)"
            ),
            format!("Why: {reason}"),
        ];
        self.ask("publish_live", root, details, input, wait)?;
        let key = self
            .vault
            .open_cloud_key()?
            .ok_or_else(|| CommandError::new("no_key", "save an Open Cloud key first"))?;
        let done = publish_place(
            transport,
            &key,
            PlaceTarget {
                universe_id,
                place_id,
            },
            PublishMode::Live(LiveConfirmation::confirmed_for(place_id)),
            &file,
            &pilotblox_roblox::publish::RETRY_WAITS,
            sleep,
        )
        .map_err(publish_error)?;
        self.keep_live_build(root, &file, done.version_number);
        Ok(serde_json::to_value(done).unwrap_or_default())
    }

    pub fn account_status(
        &self,
        transport: &dyn Transport,
    ) -> Result<crate::account::AccountStatus> {
        self.account.status(transport, &self.vault)
    }

    pub fn sign_in_start(&self, transport: &dyn Transport, email: &str) -> Result<()> {
        self.account.start(transport, email)
    }

    pub fn sign_in_verify(
        &self,
        transport: &dyn Transport,
        email: &str,
        code: &str,
        device_name: &str,
        accept_terms: bool,
    ) -> Result<crate::account::AccountStatus> {
        let install = self.install_id();
        self.account.verify(
            transport,
            &self.vault,
            email,
            code,
            device_name,
            accept_terms,
            install.as_deref(),
        )
    }

    /// This install's own id (in the app's data folder, so per OS user):
    /// signing in again with the same install keeps the same device.
    fn install_id(&self) -> Option<String> {
        let file = self.registry_file.with_file_name("install-id");
        let valid = |s: &str| s.len() == 64 && s.chars().all(|c| c.is_ascii_hexdigit());
        if let Ok(text) = std::fs::read_to_string(&file) {
            let text = text.trim().to_owned();
            if valid(&text) {
                return Some(text);
            }
        }
        // Unique enough for one computer: time, process and an address, hashed.
        let seed = format!(
            "{:?}-{}-{:p}",
            std::time::SystemTime::now(),
            std::process::id(),
            &file
        );
        let id = format!(
            "{:x}",
            <sha2::Sha256 as sha2::Digest>::digest(seed.as_bytes())
        );
        std::fs::write(&file, &id).ok()?;
        Some(id)
    }

    /// Chooses the project the agent's tools act on; it must be in the list.
    pub fn set_agent_project(&self, path: &Path) -> Result<PathBuf> {
        let root = self.listed(path)?;
        *self
            .agent_project
            .lock()
            .map_err(|_| CommandError::new("io", "lock"))? = Some(root.clone());
        Ok(root)
    }

    /// Answers one tool call from the server for the agent's project.
    pub fn answer_tool_call(&self, raw: &str) -> String {
        self.answer_tool_call_with(
            raw,
            &pilotblox_roblox::UreqTransport::new(),
            crate::approvals::APPROVAL_TIMEOUT,
            &std::thread::sleep,
        )
    }

    /// [`Self::answer_tool_call`] with the network, the approval wait and
    /// the retry sleep chosen by the caller (tests).
    pub fn answer_tool_call_with(
        &self,
        raw: &str,
        transport: &dyn Transport,
        wait: Duration,
        sleep: &dyn Fn(Duration),
    ) -> String {
        // A scheduled run opens its game first, before any project is chosen.
        let request: serde_json::Value = serde_json::from_str(raw).unwrap_or_default();
        if request.get("tool").and_then(serde_json::Value::as_str) == Some("select_project") {
            let id = request
                .get("id")
                .cloned()
                .unwrap_or(serde_json::Value::Null);
            let input = request
                .get("input")
                .cloned()
                .unwrap_or(serde_json::Value::Null);
            return match self.select_project(&input) {
                Ok(output) => serde_json::json!({ "id": id, "ok": true, "output": output }),
                Err(e) => serde_json::json!({ "id": id, "ok": false, "error": { "code": e.code, "message": e.message } }),
            }
            .to_string();
        }
        let Some(path) = self.project_of_call(&request) else {
            return crate::supervisor::no_project_reply(raw);
        };
        // The game the call names was only for choosing the folder: the tools
        // read the call without it (they refuse fields they do not know).
        let mut request = request;
        let named = request
            .as_object_mut()
            .is_some_and(|call| call.remove("project").is_some());
        let stripped = if named {
            request.to_string()
        } else {
            String::new()
        };
        let raw = if named { stripped.as_str() } else { raw };
        let Ok(root) = pilotblox_core::project::ProjectRoot::new(&path) else {
            return crate::supervisor::no_project_reply(raw);
        };
        let key = request
            .get("id")
            .and_then(serde_json::Value::as_str)
            .filter(|k| !k.is_empty())
            .map(str::to_owned);
        if let Some(key) = &key
            && let Some((_, cached)) = self
                .recent_replies
                .lock()
                .ok()
                .and_then(|r| r.iter().find(|(k, _)| k == key).cloned())
        {
            return cached;
        }
        let answer = self.answer_uncached(&path, &root, &request, raw, transport, wait, sleep);
        if let (Some(key), Ok(mut recent)) = (key, self.recent_replies.lock()) {
            recent.push_back((key, answer.clone()));
            while recent.len() > RECENT_REPLIES {
                recent.pop_front();
            }
        }
        answer
    }

    #[allow(clippy::too_many_arguments)]
    fn answer_uncached(
        &self,
        path: &Path,
        root: &pilotblox_core::project::ProjectRoot,
        request: &serde_json::Value,
        raw: &str,
        transport: &dyn Transport,
        wait: Duration,
        sleep: &dyn Fn(Duration),
    ) -> String {
        let id = request
            .get("id")
            .cloned()
            .unwrap_or(serde_json::Value::Null);
        let input = request
            .get("input")
            .cloned()
            .unwrap_or(serde_json::Value::Null);
        let reply = |result: Result<serde_json::Value>| {
            match result {
            Ok(output) => serde_json::json!({ "id": id, "ok": true, "output": output }).to_string(),
            Err(e) => serde_json::json!({ "id": id, "ok": false, "error": { "code": e.code, "message": e.message } }).to_string(),
        }
        };
        match request.get("tool").and_then(serde_json::Value::as_str) {
            Some("publish_place") => {
                reply(self.require_full().and_then(|()| {
                    self.publish_with_approval(path, &input, transport, wait, sleep)
                }))
            }
            Some("create_products") => {
                reply(self.require_full().and_then(|()| {
                    self.products_with_approval(path, &input, transport, wait, sleep)
                }))
            }
            Some("cloud_test") => reply(self.require_full().and_then(|()| {
                self.cloud_test_with_approval(path, &input, transport, wait, sleep)
            })),
            Some("rollback_live") => {
                reply(self.require_full().and_then(|()| {
                    self.rollback_with_approval(path, &input, transport, wait, sleep)
                }))
            }
            Some("studio_play")
                if input.get("action").and_then(serde_json::Value::as_str) == Some("start") =>
            {
                self.open_studio_for_test(path, sleep);
                crate::tools::handle(root, &self.toolchain_exe, raw)
            }
            _ => crate::tools::handle(root, &self.toolchain_exe, raw),
        }
    }

    pub fn pending_approval(&self) -> Option<crate::approvals::ApprovalRequest> {
        self.approvals.pending()
    }

    pub fn decide_approval(&self, id: u64, approve: bool) -> bool {
        self.approvals.decide(id, approve)
    }

    fn ask(
        &self,
        kind: &str,
        root: &Path,
        details: Vec<String>,
        input: &serde_json::Value,
        wait: Duration,
    ) -> Result<()> {
        let reason = input
            .get("reason")
            .and_then(serde_json::Value::as_str)
            .unwrap_or_default()
            .chars()
            .take(500)
            .collect();
        let project = root
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_default();
        let request = crate::approvals::ApprovalRequest {
            id: 0,
            kind: kind.to_owned(),
            project,
            details,
            reason,
        };
        match self.approvals.request(request, wait) {
            crate::approvals::Decision::Approved => Ok(()),
            crate::approvals::Decision::Declined => Err(CommandError::new(
                "declined",
                "the creator declined this action",
            )),
            crate::approvals::Decision::TimedOut => Err(CommandError::new(
                "no_answer",
                "the creator did not answer in time; ask again later",
            )),
        }
    }

    fn publish_with_approval(
        &self,
        root: &Path,
        input: &serde_json::Value,
        transport: &dyn Transport,
        wait: Duration,
        sleep: &dyn Fn(Duration),
    ) -> Result<serde_json::Value> {
        let live = input
            .get("live")
            .and_then(serde_json::Value::as_bool)
            .unwrap_or(false);
        let settings = ProjectSettings::load(root)?;
        let (Some(universe), Some(place)) = (settings.universe_id, settings.place_id) else {
            return Err(CommandError::new(
                "no_ids",
                "the project has no Roblox experience and place ids yet",
            ));
        };
        let details = vec![
            format!("Experience {universe}, place {place}"),
            if live {
                "LIVE: players get this version now".to_owned()
            } else {
                "Saved version (not live for players)".to_owned()
            },
            "Built from the project's current files".to_owned(),
        ];
        self.ask(
            if live {
                "publish_live"
            } else {
                "publish_saved"
            },
            root,
            details,
            input,
            wait,
        )?;
        let done = self.publish(root, live, live.then_some(place), transport, sleep)?;
        Ok(serde_json::to_value(done).unwrap_or_default())
    }

    /// Cloud test (F5.9): after the creator approves on screen, publishes a
    /// saved version (never live) and runs the project's test script on
    /// Roblox's servers with Open Cloud's Luau Execution, then returns the
    /// result and the logs. The approval says the script can reach the game's
    /// DataStores.
    fn cloud_test_with_approval(
        &self,
        root: &Path,
        input: &serde_json::Value,
        transport: &dyn Transport,
        wait: Duration,
        sleep: &dyn Fn(Duration),
    ) -> Result<serde_json::Value> {
        let settings = ProjectSettings::load(root)?;
        let (Some(universe), Some(place)) = (settings.universe_id, settings.place_id) else {
            return Err(CommandError::new(
                "no_ids",
                "the project has no Roblox experience and place ids yet",
            ));
        };
        let script_path = input
            .get("script")
            .and_then(serde_json::Value::as_str)
            .unwrap_or("tests/cloud.luau");
        let project = pilotblox_core::project::ProjectRoot::new(root)
            .map_err(|e| CommandError::new("not_listed", e))?;
        let file = project
            .resolve_existing(script_path)
            .map_err(|e| CommandError::new("no_script", e))?;
        let script = std::fs::read_to_string(&file)
            .map_err(|e| CommandError::new("no_script", format!("{script_path}: {e}")))?;
        let key = self
            .vault
            .open_cloud_key()?
            .ok_or_else(|| CommandError::new("no_key", "save an Open Cloud key first"))?;
        let details = vec![
            format!("Experience {universe}, place {place}"),
            "Publishes a saved version (not live for players), built from the project's current files".to_owned(),
            format!("Runs {script_path} on Roblox's servers; it can read and write this game's DataStores"),
        ];
        // Roblox answers "busy" to every publish while the place is open in Studio:
        // say so now instead of retrying for minutes after the creator approved.
        if crate::studio::place_open(place) {
            return Err(CommandError::new(
                "studio_has_place",
                "this game is open in Roblox Studio, and Roblox does not publish a place while it is open there: test it in Studio (studio_play and studio_output) instead",
            ));
        }
        // Tests approved automatically: the cloud test runs without asking (it publishes only a saved version).
        if !self.auto_tests_on() {
            self.ask("cloud_test", root, details, input, wait)?;
        }
        let published = self.publish(root, false, None, transport, sleep)?;
        let run = pilotblox_roblox::run_cloud_test(
            transport,
            &key,
            universe,
            place,
            published.version_number,
            &script,
            Duration::from_secs(120),
            pilotblox_roblox::Polling {
                interval: Duration::from_secs(3),
                attempts: 60,
            },
            sleep,
        )
        .map_err(|e| CommandError::new("cloud_test_failed", e))?;
        Ok(serde_json::json!({ "version": published.version_number, "run": run }))
    }

    /// The launch screen's view of a listed project (F5.5): ids, products,
    /// page text and images, and the copy-and-paste kit.
    pub fn launch_overview(&self, path: &Path) -> Result<crate::launch::LaunchOverview> {
        let root = self.listed(path)?;
        let project = pilotblox_core::project::ProjectRoot::new(&root)
            .map_err(|e| CommandError::new("not_listed", e))?;
        Ok(crate::launch::overview(&project))
    }

    /// A project image for the preview, as a `data:` URL.
    pub fn launch_image(&self, path: &Path, file: &str) -> Result<String> {
        let root = self.listed(path)?;
        let project = pilotblox_core::project::ProjectRoot::new(&root)
            .map_err(|e| CommandError::new("not_listed", e))?;
        crate::launch::image_data_url(&project, file).map_err(|code| CommandError::new(code, file))
    }

    fn catalog(root: &Path) -> Result<(u64, Vec<pilotblox_roblox::ProductSpec>)> {
        let settings = ProjectSettings::load(root)?;
        let Some(universe) = settings.universe_id else {
            return Err(CommandError::new(
                "no_ids",
                "the project has no Roblox experience id yet",
            ));
        };
        let text = std::fs::read_to_string(root.join("products.json"))
            .map_err(|_| CommandError::new("no_catalog", "the project has no products.json"))?;
        let catalog: Vec<pilotblox_roblox::ProductSpec> =
            serde_json::from_str(text.trim_start_matches('\u{feff}'))
                .map_err(|e| CommandError::new("bad_catalog", format!("products.json: {e}")))?;
        Ok((universe, catalog))
    }

    /// What creating the products would do: which exist (kept) and which are new,
    /// with a token of exactly that list for the confirmation.
    pub fn launch_products_plan(
        &self,
        path: &Path,
        transport: &dyn Transport,
    ) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        self.require_full()?;
        let (universe, catalog) = Self::catalog(&root)?;
        let key = self
            .vault
            .open_cloud_key()?
            .ok_or_else(|| CommandError::new("no_key", "save an Open Cloud key first"))?;
        let plan = pilotblox_roblox::plan_products(transport, &key, universe, &catalog)
            .map_err(|e| CommandError::new("products_failed", e))?;
        // Everything already exists (made earlier, or by a creation that failed half way):
        // the ids file is written here, or the game would never learn them.
        if plan.create.is_empty() && !plan.reuse.is_empty() {
            let ids: std::collections::BTreeMap<&str, u64> =
                plan.reuse.iter().map(|(k, id)| (k.as_str(), *id)).collect();
            let text = format!(
                "{}\n",
                serde_json::to_string_pretty(&ids).unwrap_or_default()
            );
            let file = root.join("products.ids.json");
            if std::fs::read_to_string(&file).ok().as_deref() != Some(text.as_str()) {
                std::fs::write(&file, text).map_err(|e| CommandError::new("io", e))?;
            }
        }
        Ok(serde_json::json!({
            "create": plan.create,
            "reuse": plan.reuse.iter().map(|(key, id)| serde_json::json!({ "key": key, "id": id })).collect::<Vec<_>>(),
            "token": crate::launch::plan_token(universe, &plan.create),
        }))
    }

    /// Creates the products the creator confirmed; refuses if the plan changed
    /// since it was shown. Writes `products.ids.json`.
    pub fn launch_products_apply(
        &self,
        path: &Path,
        token: &str,
        transport: &dyn Transport,
        sleep: &dyn Fn(Duration),
    ) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        self.require_full()?;
        let (universe, catalog) = Self::catalog(&root)?;
        let key = self
            .vault
            .open_cloud_key()?
            .ok_or_else(|| CommandError::new("no_key", "save an Open Cloud key first"))?;
        let plan = pilotblox_roblox::plan_products(transport, &key, universe, &catalog)
            .map_err(|e| CommandError::new("products_failed", e))?;
        if crate::launch::plan_token(universe, &plan.create) != token {
            return Err(CommandError::new(
                "plan_changed",
                "the products changed since you confirmed; check them again",
            ));
        }
        let confirmation = pilotblox_roblox::ProductsConfirmation::confirmed_for(&plan);
        let ids = pilotblox_roblox::apply_plan(
            transport,
            &key,
            &plan,
            &confirmation,
            Duration::from_millis(400),
            sleep,
        )
        .map_err(|e| CommandError::new("products_failed", e))?;
        let json = serde_json::to_string_pretty(&ids).unwrap_or_default();
        std::fs::write(root.join("products.ids.json"), format!("{json}\n"))
            .map_err(|e| CommandError::new("io", e))?;
        Ok(serde_json::json!({ "created": plan.create.len(), "reused": plan.reuse.len() }))
    }

    /// Uploads the icon and thumbnails listed in `page.json` to the place whose
    /// id the confirmation showed.
    pub fn launch_images(
        &self,
        path: &Path,
        confirmed_place: u64,
        transport: &dyn Transport,
        sleep: &dyn Fn(Duration),
    ) -> Result<pilotblox_roblox::PageImages> {
        let root = self.listed(path)?;
        self.require_full()?;
        let settings = ProjectSettings::load(&root)?;
        let (Some(universe_id), Some(place_id)) = (settings.universe_id, settings.place_id) else {
            return Err(CommandError::new(
                "no_ids",
                "set the experience and place ids first",
            ));
        };
        let project = pilotblox_core::project::ProjectRoot::new(&root)
            .map_err(|e| CommandError::new("not_listed", e))?;
        let (icon, thumbnails) =
            crate::launch::page_images(&project).map_err(|e| CommandError::new("bad_page", e))?;
        let key = self
            .vault
            .open_cloud_key()?
            .ok_or_else(|| CommandError::new("no_key", "save an Open Cloud key first"))?;
        let thumbs: Vec<pilotblox_roblox::Thumbnail<'_>> = thumbnails
            .iter()
            .map(|(file, alt)| pilotblox_roblox::Thumbnail {
                file,
                alt_text: alt,
            })
            .collect();
        pilotblox_roblox::set_page_images(
            transport,
            &key,
            universe_id,
            place_id,
            pilotblox_roblox::PageConfirmation::confirmed_for(confirmed_place),
            icon.as_deref(),
            &thumbs,
            pilotblox_roblox::Polling::default(),
            sleep,
        )
        .map_err(|e| CommandError::new("page_failed", e))
    }

    /// Opens a Creator Hub page of the launch kit in the browser.
    pub fn open_creator_hub(&self, url: &str) -> Result<()> {
        if !crate::launch::creator_hub_url_ok(url) {
            return Err(CommandError::new("bad_link", "not a Creator Hub page"));
        }
        spawn_browser(url)
    }

    fn products_with_approval(
        &self,
        root: &Path,
        input: &serde_json::Value,
        transport: &dyn Transport,
        wait: Duration,
        sleep: &dyn Fn(Duration),
    ) -> Result<serde_json::Value> {
        let settings = ProjectSettings::load(root)?;
        let Some(universe) = settings.universe_id else {
            return Err(CommandError::new(
                "no_ids",
                "the project has no Roblox experience id yet",
            ));
        };
        let text = std::fs::read_to_string(root.join("products.json"))
            .map_err(|_| CommandError::new("no_catalog", "the project has no products.json"))?;
        let catalog: Vec<pilotblox_roblox::ProductSpec> =
            serde_json::from_str(text.trim_start_matches('\u{feff}'))
                .map_err(|e| CommandError::new("bad_catalog", format!("products.json: {e}")))?;
        let key = self
            .vault
            .open_cloud_key()?
            .ok_or_else(|| CommandError::new("no_key", "save an Open Cloud key first"))?;
        let plan = pilotblox_roblox::plan_products(transport, &key, universe, &catalog)
            .map_err(|e| CommandError::new("products_failed", e))?;
        if !plan.create.is_empty() {
            let mut details: Vec<String> = plan
                .create
                .iter()
                .map(|p| format!("Create \"{}\" for {} Robux", p.name, p.price))
                .collect();
            details.push(format!("{} already exist and are kept", plan.reuse.len()));
            self.ask("create_products", root, details, input, wait)?;
        }
        let confirmation = pilotblox_roblox::ProductsConfirmation::confirmed_for(&plan);
        let ids = pilotblox_roblox::apply_plan(
            transport,
            &key,
            &plan,
            &confirmation,
            Duration::from_millis(400),
            sleep,
        )
        .map_err(|e| CommandError::new("products_failed", e))?;
        let json = serde_json::to_string_pretty(&ids).unwrap_or_default();
        std::fs::write(root.join("products.ids.json"), format!("{json}\n"))
            .map_err(|e| CommandError::new("io", e))?;
        Ok(
            serde_json::json!({ "created": plan.create.len(), "reused": plan.reuse.len(), "ids": ids }),
        )
    }

    fn session_path(id: &str) -> Result<String> {
        if id.len() == 36 && id.chars().all(|c| c.is_ascii_hexdigit() || c == '-') {
            Ok(format!("/sessions/{id}"))
        } else {
            Err(CommandError::new("not_found", "no such session"))
        }
    }

    /// Asks the agent to work on `task` in the open project. `kind` says
    /// what the run is for (the server picks its instructions from it);
    /// without one it is a plain work cycle.
    pub fn start_session(
        &self,
        transport: &dyn Transport,
        task: &str,
        kind: Option<&str>,
        path: Option<&Path>,
    ) -> Result<serde_json::Value> {
        let project = self.run_project(path)?;
        // The game's id (not its path), so each game page shows its own history.
        let project_id = Self::project_id(&project);
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/sessions",
            // parallel: this app routes each tool call to the call's own game, so the
            // server may run another game's session on this computer at the same time.
            Some(serde_json::json!({ "task": task, "projectId": project_id, "kind": kind, "parallel": true })),
        )
    }

    // ---- runs on the creator's own Claude account (decision 13, reopened 2026-11-22)

    fn own_claude_file(&self) -> PathBuf {
        self.registry_file.with_file_name("ai-account")
    }

    /// Which of the creator's own AI accounts runs the agent on this computer, if any.
    pub fn own_ai(&self) -> Option<crate::own_claude::Provider> {
        std::fs::read_to_string(self.own_claude_file())
            .ok()
            .and_then(|t| crate::own_claude::Provider::parse(&t))
    }

    /// Whether the agent runs on one of the creator's own AI accounts (no credits).
    pub fn own_claude_on(&self) -> bool {
        self.own_ai().is_some()
    }

    /// Picks the creator's Claude or Codex account, or none (PilotBlox's credits).
    pub fn set_own_ai(
        &self,
        provider: Option<crate::own_claude::Provider>,
    ) -> Result<Option<crate::own_claude::Provider>> {
        let file = self.own_claude_file();
        match provider {
            Some(provider) => std::fs::write(&file, format!("{}\n", provider.as_str()))
                .map_err(|e| CommandError::new("io", e))?,
            None if file.exists() => {
                std::fs::remove_file(&file).map_err(|e| CommandError::new("io", e))?
            }
            None => {}
        }
        Ok(provider)
    }

    fn auto_tests_file(&self) -> PathBuf {
        self.registry_file.with_file_name("auto-tests")
    }

    /// Whether tests run without asking: the agent's cloud test needs no
    /// approval, and Studio is opened for a play test when it is closed.
    /// Publishing, products and spending still ask.
    pub fn auto_tests_on(&self) -> bool {
        std::fs::read_to_string(self.auto_tests_file()).is_ok_and(|t| t.trim() == "on")
    }

    pub fn set_auto_tests(&self, on: bool) -> Result<bool> {
        let file = self.auto_tests_file();
        if on {
            if let Some(dir) = file.parent() {
                std::fs::create_dir_all(dir).map_err(|e| CommandError::new("io", e))?;
            }
            std::fs::write(&file, "on\n").map_err(|e| CommandError::new("io", e))?;
        } else if file.exists() {
            std::fs::remove_file(&file).map_err(|e| CommandError::new("io", e))?;
        }
        Ok(on)
    }

    /// With tests approved automatically: opens this game in Studio when it is
    /// not open there, and waits (up to 2.5 minutes) until it is, so the
    /// agent's play test can run. Does nothing otherwise.
    fn open_studio_for_test(&self, path: &Path, sleep: &dyn Fn(Duration)) {
        if !self.auto_tests_on() {
            return;
        }
        let Ok(Some(place)) = self.studio_place(path) else {
            return;
        };
        if crate::studio::place_open(place) || self.open_in_studio(path).is_err() {
            return;
        }
        for _ in 0..30 {
            sleep(Duration::from_secs(5));
            if crate::studio::place_open(place) {
                // Studio lists the place before its scripts can run: a moment more.
                sleep(Duration::from_secs(5));
                return;
            }
        }
    }

    fn image_account_file(&self) -> PathBuf {
        self.registry_file.with_file_name("image-account")
    }

    /// Whether game page images are made with the creator's ChatGPT plan
    /// (Codex) instead of PilotBlox's credits. Claude makes no images.
    pub fn images_on_codex(&self) -> bool {
        std::fs::read_to_string(self.image_account_file()).is_ok_and(|t| t.trim() == "codex")
    }

    pub fn set_images_on_codex(&self, on: bool) -> Result<bool> {
        let file = self.image_account_file();
        if on {
            std::fs::write(&file, "codex\n").map_err(|e| CommandError::new("io", e))?;
        } else if file.exists() {
            std::fs::remove_file(&file).map_err(|e| CommandError::new("io", e))?;
        }
        Ok(on)
    }

    /// The request for Codex to make an icon or thumbnail on the creator's plan (no credit charged).
    pub fn own_image_prompt(
        &self,
        transport: &dyn Transport,
        kind: &str,
        title: &str,
        about: &str,
        scene: &str,
    ) -> Result<String> {
        if kind != "icon" && kind != "thumbnail" {
            return Err(CommandError::new("invalid_image", "icon or thumbnail"));
        }
        let answer = self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/images",
            Some(serde_json::json!({ "kind": kind, "title": title, "about": about, "scene": scene, "own": "codex" })),
        )?;
        answer
            .get("prompt")
            .and_then(serde_json::Value::as_str)
            .map(str::to_owned)
            .ok_or_else(|| CommandError::new("server", "the server sent no image request"))
    }

    pub fn set_own_claude(&self, on: bool) -> Result<bool> {
        self.set_own_ai(on.then_some(crate::own_claude::Provider::Claude))
            .map(|p| p.is_some())
    }

    /// Where a run's instruction and MCP files live while it goes on.
    pub fn own_run_dir(&self, id: &str) -> PathBuf {
        self.registry_file.with_file_name("own-runs").join(
            id.chars()
                .filter(|c| c.is_ascii_hexdigit() || *c == '-')
                .collect::<String>(),
        )
    }

    /// The open project the agent works in.
    pub fn agent_project_path(&self) -> Option<PathBuf> {
        self.agent_project.lock().ok().and_then(|p| p.clone())
    }

    /// The game a new run works on: the one the screen names (it must be in
    /// the list), else the open one.
    pub fn run_project(&self, path: Option<&Path>) -> Result<PathBuf> {
        match path {
            Some(path) => self.listed(path),
            None => self
                .agent_project_path()
                .ok_or_else(|| CommandError::new("no_project", "open a project first")),
        }
    }

    /// Asks the server for a run on the creator's own account: its id, instructions and tools.
    pub fn start_own_session(
        &self,
        transport: &dyn Transport,
        provider: crate::own_claude::Provider,
        task: &str,
        kind: Option<&str>,
        project: &Path,
    ) -> Result<serde_json::Value> {
        let project_id = Self::project_id(project);
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/sessions/own",
            Some(serde_json::json!({ "task": task, "projectId": project_id, "kind": kind, "provider": provider.as_str(), "parallel": true })),
        )
    }

    /// Reports on a run on the creator's own account (`report`, `tool` or `finish`).
    pub fn own_session_call(
        &self,
        transport: &dyn Transport,
        path: &str,
        body: serde_json::Value,
    ) -> Result<serde_json::Value> {
        let allowed = path
            .strip_prefix("/sessions/")
            .and_then(|rest| rest.split_once("/own/"))
            .is_some_and(|(id, action)| {
                Self::session_path(id).is_ok() && matches!(action, "report" | "tool" | "finish")
            });
        if !allowed {
            return Err(CommandError::new("not_found", "no such session"));
        }
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            path,
            Some(body),
        )
    }

    pub fn sessions(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/sessions",
            None,
        )
    }

    pub fn session(&self, transport: &dyn Transport, id: &str) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            &Self::session_path(id)?,
            None,
        )
    }

    pub fn stop_session(&self, transport: &dyn Transport, id: &str) -> Result<serde_json::Value> {
        let path = format!("{}/stop", Self::session_path(id)?);
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            &path,
            None,
        )
    }

    /// The id the server knows a project by: the first 16 bytes of the
    /// SHA-256 of its path (lowercase on Windows). The path never leaves
    /// this computer.
    pub fn project_id(path: &Path) -> String {
        use sha2::{Digest, Sha256};
        let text = path.to_string_lossy();
        let text = if cfg!(windows) {
            text.to_lowercase()
        } else {
            text.into_owned()
        };
        Sha256::digest(text.as_bytes())
            .iter()
            .take(16)
            .map(|b| format!("{b:02x}"))
            .collect()
    }

    /// The registered project with this id (the hash the server knows it by).
    fn project_with_id(&self, wanted: &str) -> Result<(PathBuf, String)> {
        let registry = self.registry()?;
        let entry = registry
            .entries()
            .iter()
            .find(|e| Self::project_id(&e.path) == wanted)
            .ok_or_else(|| {
                CommandError::new(
                    "unknown_project",
                    "this computer has no project with that id",
                )
            })?;
        if !entry.path.is_dir() {
            return Err(CommandError::new(
                "project_missing",
                "the project folder was moved or deleted",
            ));
        }
        Ok((entry.path.clone(), entry.name.clone()))
    }

    /// Makes the registered project with this id the agent's project.
    pub fn select_project(&self, input: &serde_json::Value) -> Result<serde_json::Value> {
        let wanted = input
            .get("projectId")
            .and_then(serde_json::Value::as_str)
            .unwrap_or_default();
        let (path, name) = self.project_with_id(wanted)?;
        self.set_agent_project(&path)?;
        Ok(serde_json::json!({ "name": name }))
    }

    /// The project a tool call acts on: the one the call names (each run
    /// carries its own game, so two games can run at once), else the open one
    /// (servers and runs from before that).
    fn project_of_call(&self, request: &serde_json::Value) -> Option<PathBuf> {
        match request.get("project").and_then(serde_json::Value::as_str) {
            Some(id) if !id.is_empty() => self.project_with_id(id).ok().map(|(path, _)| path),
            _ => self.agent_project.lock().ok().and_then(|p| p.clone()),
        }
    }

    pub fn schedules(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/schedules",
            None,
        )
    }

    /// Saves a schedule for a registered project (the server checks the rest).
    pub fn save_schedule(
        &self,
        transport: &dyn Transport,
        path: &Path,
        mut schedule: serde_json::Value,
    ) -> Result<serde_json::Value> {
        let registry = self.registry()?;
        let entry = registry
            .entries()
            .iter()
            .find(|e| e.path == path)
            .ok_or_else(|| {
                CommandError::new("not_listed", "open this project in PilotBlox first")
            })?;
        let Some(fields) = schedule.as_object_mut() else {
            return Err(CommandError::new("invalid_schedule", "send a schedule"));
        };
        fields.insert("projectId".into(), Self::project_id(&entry.path).into());
        fields.insert("projectName".into(), entry.name.clone().into());
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/schedules",
            Some(schedule),
        )
    }

    /// Starts cycles in a row on a registered project (the server stops them
    /// at the creator's limits).
    pub fn autonomy_start(
        &self,
        transport: &dyn Transport,
        path: &Path,
        max_cycles: u32,
    ) -> Result<serde_json::Value> {
        let registry = self.registry()?;
        let entry = registry
            .entries()
            .iter()
            .find(|e| e.path == path)
            .ok_or_else(|| {
                CommandError::new("not_listed", "open this project in PilotBlox first")
            })?;
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/autonomy",
            Some(serde_json::json!({
                "projectId": Self::project_id(&entry.path),
                "projectName": entry.name,
                "maxCycles": max_cycles,
            })),
        )
    }

    /// Everything PilotBlox keeps about the account, saved as JSON in `folder`
    /// (the Downloads folder in the app). Returns the file written.
    pub fn export_account(&self, transport: &dyn Transport, folder: &Path) -> Result<PathBuf> {
        let data = self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/account/export",
            None,
        )?;
        std::fs::create_dir_all(folder).map_err(|e| CommandError::new("io", e))?;
        let file = folder.join(format!("pilotblox-account-{}.json", now()));
        let text = serde_json::to_string_pretty(&data).map_err(|e| CommandError::new("io", e))?;
        std::fs::write(&file, text).map_err(|e| CommandError::new("io", e))?;
        Ok(file)
    }

    /// Deletes the PilotBlox account (the server asks for the e-mail typed) and
    /// forgets the session here. Projects and files on this computer stay.
    pub fn delete_account(
        &self,
        transport: &dyn Transport,
        confirm_email: &str,
    ) -> Result<crate::account::AccountStatus> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/account/delete",
            Some(serde_json::json!({ "confirmEmail": confirm_email })),
        )?;
        self.account.sign_out(transport, &self.vault)
    }

    /// The account's notices (approvals waiting, versions published, alerts).
    pub fn notifications(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/notifications",
            None,
        )
    }

    pub fn notifications_read(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/notifications/read",
            None,
        )
    }

    /// The account's telemetry tokens (never the tokens themselves).
    pub fn telemetry_list(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/telemetry",
            None,
        )
    }

    /// Creates or replaces a registered game's telemetry token; the token comes back once.
    pub fn telemetry_create(
        &self,
        transport: &dyn Transport,
        path: &Path,
    ) -> Result<serde_json::Value> {
        let registry = self.registry()?;
        let entry = registry
            .entries()
            .iter()
            .find(|e| e.path == path)
            .ok_or_else(|| {
                CommandError::new("not_listed", "open this project in PilotBlox first")
            })?;
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/telemetry",
            Some(serde_json::json!({ "projectId": Self::project_id(&entry.path), "name": entry.name })),
        )
    }

    fn telemetry_path(id: &str, suffix: &str) -> Result<String> {
        if id.len() == 36 && id.chars().all(|c| c.is_ascii_hexdigit() || c == '-') {
            Ok(format!("/telemetry/{id}{suffix}"))
        } else {
            Err(CommandError::new("not_found", "no such telemetry token"))
        }
    }

    pub fn telemetry_revoke(
        &self,
        transport: &dyn Transport,
        id: &str,
    ) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Delete,
            &Self::telemetry_path(id, "")?,
            None,
        )
    }

    /// Writes the telemetry kit into the game (through this computer's bridge) and commits it.
    pub fn telemetry_install(
        &self,
        transport: &dyn Transport,
        id: &str,
    ) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            &Self::telemetry_path(id, "/install")?,
            None,
        )
    }

    /// Players, retention, funnels, Robux and errors over the last 30 days.
    pub fn telemetry_summary(
        &self,
        transport: &dyn Transport,
        id: &str,
    ) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            &Self::telemetry_path(id, "/summary")?,
            None,
        )
    }

    pub fn telemetry_days(&self, transport: &dyn Transport, id: &str) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            &Self::telemetry_path(id, "/days")?,
            None,
        )
    }

    pub fn autonomy_runs(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/autonomy",
            None,
        )
    }

    pub fn autonomy_stop(&self, transport: &dyn Transport, id: &str) -> Result<serde_json::Value> {
        if !(id.len() == 36 && id.chars().all(|c| c.is_ascii_hexdigit() || c == '-')) {
            return Err(CommandError::new("not_found", "no such run"));
        }
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            &format!("/autonomy/{id}/stop"),
            None,
        )
    }

    pub fn delete_schedule(
        &self,
        transport: &dyn Transport,
        id: &str,
    ) -> Result<serde_json::Value> {
        if !(id.len() == 36 && id.chars().all(|c| c.is_ascii_hexdigit() || c == '-')) {
            return Err(CommandError::new("not_found", "no such schedule"));
        }
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Delete,
            &format!("/schedules/{id}"),
            None,
        )
    }

    /// The request body for a new idea: the theme trimmed, empty meaning
    /// "choose one", and at most 500 characters; the concept comes back in
    /// `language` (one of the app's, English otherwise).
    pub fn idea_request(theme: &str, language: &str) -> Result<serde_json::Value> {
        let language = if ["en", "es", "pt", "zh"].contains(&language) {
            language
        } else {
            "en"
        };
        let theme = theme.trim();
        if theme.chars().count() > 500 {
            return Err(CommandError::new(
                "invalid_theme",
                "the theme has more than 500 characters",
            ));
        }
        Ok(if theme.is_empty() {
            serde_json::json!({ "language": language })
        } else {
            serde_json::json!({ "theme": theme, "language": language })
        })
    }

    /// Starts writing and scoring a game idea on the server; the answer is a
    /// job (`jobId`) that `idea_job` follows while the idea is written. With
    /// `own`, the model calls wait for the app to run them on the creator's
    /// Claude plan (`own_ideas`), and no credit is charged.
    pub fn new_idea(
        &self,
        transport: &dyn Transport,
        theme: &str,
        language: &str,
        own: Option<&str>,
        audience: &str,
    ) -> Result<serde_json::Value> {
        let mut body = Self::idea_request(theme, language)?;
        body["live"] = serde_json::Value::Bool(true);
        if let Some(own) = own {
            body["own"] = serde_json::Value::from(own);
        }
        Self::add_audience(&mut body, audience);
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/ideas",
            Some(body),
        )
    }

    /// The players the creator wants, trimmed to 200 characters, when given.
    fn add_audience(body: &mut serde_json::Value, audience: &str) {
        let audience: String = audience.trim().chars().take(200).collect();
        if !audience.is_empty() {
            body["audience"] = serde_json::Value::String(audience);
        }
    }

    /// Asks the server to rewrite a card of the improvement board as a task
    /// for one work cycle; the answer is a job followed like an idea.
    pub fn polish_card(
        &self,
        transport: &dyn Transport,
        text: &str,
        game: &str,
        audience: &str,
        language: &str,
        own: Option<&str>,
    ) -> Result<serde_json::Value> {
        let text = text.trim();
        if text.is_empty() || text.chars().count() > 2000 {
            return Err(CommandError::new(
                "invalid_task",
                "describe the card in 1 to 2000 characters",
            ));
        }
        let language = if ["en", "es", "pt", "zh"].contains(&language) {
            language
        } else {
            "en"
        };
        let game: String = game.trim().chars().take(600).collect();
        let mut body =
            serde_json::json!({ "text": text, "game": game, "language": language, "live": true });
        if let Some(own) = own {
            body["own"] = serde_json::Value::from(own);
        }
        Self::add_audience(&mut body, audience);
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/cards/polish",
            Some(body),
        )
    }

    /// Sends back one model call of an idea run on the creator's Claude plan.
    pub fn answer_idea_step(
        &self,
        transport: &dyn Transport,
        job: &str,
        step: &str,
        body: serde_json::Value,
    ) -> Result<serde_json::Value> {
        if !(crate::own_ideas::valid_id(job) && crate::own_ideas::valid_id(step)) {
            return Err(CommandError::new("not_found", "no such idea job"));
        }
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            &format!("/ideas/jobs/{job}/steps/{step}"),
            Some(body),
        )
    }

    /// An idea being written: its stage, the fields so far, then the idea.
    pub fn idea_job(&self, transport: &dyn Transport, id: &str) -> Result<serde_json::Value> {
        if !(id.len() == 36 && id.chars().all(|c| c.is_ascii_hexdigit() || c == '-')) {
            return Err(CommandError::new("not_found", "no such idea job"));
        }
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            &format!("/ideas/jobs/{id}"),
            None,
        )
    }

    /// Moves the current subscription to a bigger plan (Paddle charges the
    /// prorated difference); the license follows once Paddle confirms.
    pub fn upgrade_plan(&self, transport: &dyn Transport, plan: &str) -> Result<serde_json::Value> {
        if !["creator", "pro", "studio"].contains(&plan) {
            return Err(CommandError::new("invalid_plan", "no such plan"));
        }
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/billing/upgrade",
            Some(serde_json::json!({ "plan": plan })),
        )
    }

    /// Opens Paddle's checkout for a plan in the browser (Creator, Pro or
    /// Studio); the license follows once the payment is confirmed.
    pub fn subscribe(&self, transport: &dyn Transport, plan: &str) -> Result<String> {
        if !["creator", "pro", "studio"].contains(&plan) {
            return Err(CommandError::new("invalid_plan", "no such plan"));
        }
        let answer = self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/billing/checkout",
            Some(serde_json::json!({ "plan": plan })),
        )?;
        let url = answer
            .get("url")
            .and_then(|u| u.as_str())
            .filter(|u| checkout_url_ok(u))
            .ok_or_else(|| {
                CommandError::new(
                    "checkout_failed",
                    "the server did not send a valid checkout",
                )
            })?
            .to_string();
        open_in_browser(&url)?;
        Ok(url)
    }

    /// Improves one of the account's ideas on the server and scores the new
    /// version (about a minute). `focus` is optional, at most 500 characters.
    #[allow(clippy::too_many_arguments)]
    pub fn review_idea(
        &self,
        transport: &dyn Transport,
        id: &str,
        focus: &str,
        language: &str,
        change: &str,
        own: Option<&str>,
        audience: &str,
    ) -> Result<serde_json::Value> {
        if !(id.len() == 36 && id.chars().all(|c| c.is_ascii_hexdigit() || c == '-')) {
            return Err(CommandError::new("not_found", "no such idea"));
        }
        // Same rules as a theme: trimmed, optional, at most 500 characters.
        let mut body = Self::idea_request(focus, language)?;
        if let Some(focus) = body.as_object_mut().and_then(|map| map.remove("theme")) {
            body["focus"] = focus;
        }
        body["live"] = serde_json::Value::Bool(true);
        // What the creator wants changed in the idea (optional, at most 1000 characters).
        let change = change.trim();
        if change.chars().count() > 1000 {
            return Err(CommandError::new(
                "invalid_theme",
                "the change has more than 1000 characters",
            ));
        }
        if !change.is_empty() {
            body["change"] = serde_json::Value::String(change.to_owned());
        }
        if let Some(own) = own {
            body["own"] = serde_json::Value::from(own);
        }
        Self::add_audience(&mut body, audience);
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            &format!("/ideas/{id}/review"),
            Some(body),
        )
    }

    pub fn ideas(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/ideas",
            None,
        )
    }

    /// The creator's spending limits and what was spent today and this month.
    pub fn usage(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/usage",
            None,
        )
    }

    /// The subscription as the server sees it: plan, status (active, past_due…),
    /// whether a cancellation is scheduled.
    pub fn billing_status(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/billing",
            None,
        )
    }

    /// The AI credit wallet: balance, usual cost of a run, lots and latest entries.
    pub fn wallet(&self, transport: &dyn Transport) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Get,
            "/wallet",
            None,
        )
    }

    /// Starts a top-up: the server creates Paddle's checkout and this opens it
    /// in the browser, where the creator pays (or gives up). Returns the URL.
    /// `accept_used_credit`: the creator ticked that used credit is not refundable.
    pub fn wallet_topup(
        &self,
        transport: &dyn Transport,
        amount_usd: u32,
        accept_used_credit: bool,
    ) -> Result<String> {
        let answer = self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/wallet/topup",
            Some(serde_json::json!({ "amountUsd": amount_usd, "acceptUsedCredit": accept_used_credit })),
        )?;
        let url = answer
            .get("url")
            .and_then(|u| u.as_str())
            .filter(|u| checkout_url_ok(u))
            .ok_or_else(|| {
                CommandError::new(
                    "checkout_failed",
                    "the server did not send a valid checkout",
                )
            })?
            .to_string();
        open_in_browser(&url)?;
        Ok(url)
    }

    /// Asks for a refund of a top-up's unused credit (within 14 days; the
    /// server takes the credit out and asks Paddle to refund it).
    pub fn refund_topup(
        &self,
        transport: &dyn Transport,
        topup_id: &str,
    ) -> Result<serde_json::Value> {
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/wallet/refund",
            Some(serde_json::json!({ "topupId": topup_id })),
        )
    }

    /// Saves the automatic top-up (off by default; the server checks the amount and the ceiling).
    pub fn set_auto_topup(
        &self,
        transport: &dyn Transport,
        settings: &AutoTopUp,
    ) -> Result<serde_json::Value> {
        let body = serde_json::to_value(settings)
            .map_err(|e| CommandError::new("invalid_settings", e.to_string()))?;
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/wallet/auto",
            Some(body),
        )
    }

    /// Saves the creator's limits (the server checks ranges and order).
    pub fn set_limits(
        &self,
        transport: &dyn Transport,
        limits: &SpendLimits,
    ) -> Result<serde_json::Value> {
        let body = serde_json::to_value(limits)
            .map_err(|e| CommandError::new("invalid_limits", e.to_string()))?;
        self.account.authed(
            transport,
            &self.vault,
            pilotblox_roblox::http::Method::Post,
            "/limits",
            Some(body),
        )
    }

    /// The access token for the bridge; `fresh` renews it first.
    pub fn bridge_token(&self, transport: &dyn Transport, fresh: bool) -> Result<Option<String>> {
        if fresh {
            self.account.forget_access();
        }
        Ok(self
            .account
            .access_token(transport, &self.vault)?
            .map(|t| t.as_str().to_owned()))
    }

    pub fn sign_out(&self, transport: &dyn Transport) -> Result<crate::account::AccountStatus> {
        self.account.sign_out(transport, &self.vault)
    }

    pub fn remove_device(
        &self,
        transport: &dyn Transport,
        device_id: &str,
    ) -> Result<crate::account::AccountStatus> {
        self.account
            .remove_device(transport, &self.vault, device_id)
    }

    pub fn key_status(&self) -> Result<KeyStatus> {
        let key = self.vault.open_cloud_key()?;
        Ok(KeyStatus {
            saved: key.is_some(),
            hint: key.map(|k| k.hint()),
        })
    }

    pub fn save_key(&self, pasted: &str) -> Result<KeyStatus> {
        let key = self.vault.save_open_cloud_key(pasted)?;
        Ok(KeyStatus {
            saved: true,
            hint: Some(key.hint()),
        })
    }

    pub fn forget_key(&self) -> Result<KeyStatus> {
        self.vault.forget_open_cloud_key()?;
        Ok(KeyStatus {
            saved: false,
            hint: None,
        })
    }

    pub fn check_key(&self, transport: &dyn Transport) -> Result<KeyReport> {
        let key = self
            .vault
            .open_cloud_key()?
            .ok_or_else(|| CommandError::new("no_key", "save an Open Cloud key first"))?;
        check_key(transport, &key).map_err(|e| CommandError::new("key_check_failed", e))
    }

    // The creator's own Roblox sign-in (decision 14): the session stays in the
    // system vault of this machine and goes only to roblox.com.

    fn roblox_session(&self) -> Result<pilotblox_roblox::RobloxSession> {
        self.vault
            .roblox_session()?
            .ok_or_else(|| CommandError::new("roblox_signed_out", "sign in to Roblox first"))
    }

    /// Who is signed in, checked with Roblox. A session Roblox ended is
    /// forgotten here too.
    pub fn roblox_status(
        &self,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<RobloxStatus> {
        let Some(session) = self.vault.roblox_session()? else {
            return Ok(RobloxStatus::default());
        };
        match pilotblox_roblox::session::who(&pilotblox_roblox::Web::new(transport, &session)) {
            Ok(account) => Ok(RobloxStatus {
                signed_in: true,
                account: Some(account),
                ended: false,
            }),
            Err(pilotblox_roblox::SessionError::SignedOut) => {
                self.vault.forget_roblox_session()?;
                Ok(RobloxStatus {
                    signed_in: false,
                    account: None,
                    ended: true,
                })
            }
            Err(error) => Err(roblox_error(error)),
        }
    }

    /// Keeps a session the login window caught, once Roblox says it works.
    pub fn save_roblox_session(
        &self,
        session: &pilotblox_roblox::RobloxSession,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<pilotblox_roblox::RobloxAccount> {
        let account =
            pilotblox_roblox::session::who(&pilotblox_roblox::Web::new(transport, session))
                .map_err(roblox_error)?;
        self.vault.save_roblox_session(session)?;
        Ok(account)
    }

    /// Ends the session on Roblox (best effort) and forgets it here.
    pub fn roblox_sign_out(
        &self,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<RobloxStatus> {
        if let Some(session) = self.vault.roblox_session()? {
            let _ = pilotblox_roblox::session::sign_out(&pilotblox_roblox::Web::new(
                transport, &session,
            ));
        }
        self.vault.forget_roblox_session()?;
        Ok(RobloxStatus::default())
    }

    /// Creates a private experience with the creator's session and links the
    /// game to it (`pilotblox.json`).
    pub fn roblox_create_experience(
        &self,
        path: &Path,
        name: &str,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<pilotblox_roblox::NewExperience> {
        let root = self.listed(path)?;
        let mut settings = ProjectSettings::load(&root)?;
        if settings.universe_id.is_some() {
            return Err(CommandError::new(
                "already_linked",
                "this game is already linked to an experience",
            ));
        }
        let session = self.roblox_session()?;
        let made = pilotblox_roblox::session::create_experience(
            &pilotblox_roblox::Web::new(transport, &session),
            name,
        )
        .map_err(roblox_error)?;
        settings.universe_id = Some(made.universe_id);
        settings.place_id = Some(made.place_id);
        self.save_project_settings(path, settings)?;
        Ok(made)
    }

    /// Sends `page.json`'s name, description and translations to the
    /// experience whose id the confirmation showed.
    pub fn roblox_page_text(
        &self,
        path: &Path,
        confirmed_universe: u64,
        transport: &dyn pilotblox_roblox::WebTransport,
        sleep: &dyn Fn(Duration),
    ) -> Result<pilotblox_roblox::PageTextSent> {
        let root = self.listed(path)?;
        let universe = self.linked_universe(&root)?;
        let project = pilotblox_core::project::ProjectRoot::new(&root)
            .map_err(|e| CommandError::new("not_listed", e))?;
        let page =
            crate::launch::page_text(&project).map_err(|e| CommandError::new("bad_page", e))?;
        let session = self.roblox_session()?;
        pilotblox_roblox::session::set_page_text(
            &pilotblox_roblox::Web::new(transport, &session),
            universe,
            pilotblox_roblox::WebConfirmation::confirmed_for(confirmed_universe),
            &page,
            sleep,
        )
        .map_err(roblox_error)
    }

    /// Opens the experience to everyone.
    pub fn roblox_make_public(
        &self,
        path: &Path,
        confirmed_universe: u64,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<()> {
        let root = self.listed(path)?;
        let universe = self.linked_universe(&root)?;
        let session = self.roblox_session()?;
        pilotblox_roblox::session::make_public(
            &pilotblox_roblox::Web::new(transport, &session),
            universe,
            pilotblox_roblox::WebConfirmation::confirmed_for(confirmed_universe),
        )
        .map_err(roblox_error)
    }

    fn pass_catalog(root: &Path) -> Result<Vec<pilotblox_roblox::PassSpec>> {
        let text = std::fs::read_to_string(root.join("passes.json"))
            .map_err(|_| CommandError::new("no_passes", "the project has no passes.json"))?;
        let list: Vec<pilotblox_roblox::PassSpec> =
            serde_json::from_str(text.trim_start_matches('\u{feff}'))
                .map_err(|e| CommandError::new("bad_passes", format!("passes.json: {e}")))?;
        pilotblox_roblox::validate_passes(&list).map_err(|e| CommandError::new("bad_passes", e))?;
        Ok(list)
    }

    /// What creating the game passes would do (kept by name, or new), with
    /// the Roblox sign-in: Open Cloud keys rarely have the game pass scope.
    pub fn launch_passes_plan(
        &self,
        path: &Path,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        self.require_full()?;
        let universe = self.linked_universe(&root)?;
        let specs = Self::pass_catalog(&root)?;
        let session = self.roblox_session()?;
        let plan = pilotblox_roblox::plan_passes(
            &pilotblox_roblox::Web::new(transport, &session),
            universe,
            &specs,
        )
        .map_err(roblox_error)?;
        Ok(serde_json::json!({
            "create": plan.create,
            "reuse": plan.reuse.iter().map(|(key, id)| serde_json::json!({ "key": key, "id": id })).collect::<Vec<_>>(),
            "token": crate::launch::passes_token(universe, &plan.create),
        }))
    }

    /// Creates the passes the creator confirmed and writes every key's id to `passes.ids.json`.
    pub fn launch_passes_apply(
        &self,
        path: &Path,
        token: &str,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        self.require_full()?;
        let universe = self.linked_universe(&root)?;
        let specs = Self::pass_catalog(&root)?;
        let session = self.roblox_session()?;
        let web = pilotblox_roblox::Web::new(transport, &session);
        let plan = pilotblox_roblox::plan_passes(&web, universe, &specs).map_err(roblox_error)?;
        if crate::launch::passes_token(universe, &plan.create) != token {
            return Err(CommandError::new(
                "plan_changed",
                "the passes changed since you confirmed; check them again",
            ));
        }
        let ids = pilotblox_roblox::apply_passes(
            &web,
            &plan,
            pilotblox_roblox::WebConfirmation::confirmed_for(universe),
        )
        .map_err(roblox_error)?;
        let json = serde_json::to_string_pretty(&ids).unwrap_or_default();
        std::fs::write(root.join("passes.ids.json"), format!("{json}\n"))
            .map_err(|e| CommandError::new("io", e))?;
        Ok(serde_json::json!({ "created": plan.create.len(), "reused": plan.reuse.len() }))
    }

    /// Sets the start place's players per server to what `page.json` asks
    /// for, on the experience whose id the confirmation showed.
    pub fn roblox_server_size(
        &self,
        path: &Path,
        confirmed_universe: u64,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<u32> {
        let root = self.listed(path)?;
        let settings = ProjectSettings::load(&root)?;
        let (Some(universe), Some(place)) = (settings.universe_id, settings.place_id) else {
            return Err(CommandError::new(
                "no_ids",
                "the project has no Roblox experience id yet",
            ));
        };
        let project = pilotblox_core::project::ProjectRoot::new(&root)
            .map_err(|e| CommandError::new("not_listed", e))?;
        let size = crate::launch::page_server_size(&project)
            .map_err(|e| CommandError::new("bad_page", e))?
            .ok_or_else(|| CommandError::new("bad_page", "page.json sets no serverSize"))?;
        let session = self.roblox_session()?;
        pilotblox_roblox::set_server_size(
            &pilotblox_roblox::Web::new(transport, &session),
            universe,
            place,
            size,
            pilotblox_roblox::WebConfirmation::confirmed_for(confirmed_universe),
        )
        .map_err(roblox_error)?;
        Ok(size)
    }

    /// Turns on Studio's access to the experience's APIs (saving in play tests).
    pub fn roblox_studio_api_access(
        &self,
        path: &Path,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<()> {
        let root = self.listed(path)?;
        let universe = self.linked_universe(&root)?;
        let session = self.roblox_session()?;
        pilotblox_roblox::allow_studio_api_access(
            &pilotblox_roblox::Web::new(transport, &session),
            universe,
            pilotblox_roblox::WebConfirmation::confirmed_for(universe),
        )
        .map_err(roblox_error)
    }

    /// Fetches the experience's questionnaire into `questionnaire.questions.json`
    /// (and Roblox's full answer into `questionnaire.raw.json`), for the agent to answer.
    pub fn roblox_questionnaire_fetch(
        &self,
        path: &Path,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        let universe = self.linked_universe(&root)?;
        let session = self.roblox_session()?;
        let (questions, raw) = pilotblox_roblox::questionnaire::fetch(
            &pilotblox_roblox::Web::new(transport, &session),
            universe,
        )
        .map_err(roblox_error)?;
        let write = |name: &str, value: &serde_json::Value| {
            let text = serde_json::to_string_pretty(value).unwrap_or_default();
            std::fs::write(root.join(name), format!("{text}\n"))
                .map_err(|e| CommandError::new("io", e))
        };
        write(
            "questionnaire.questions.json",
            &serde_json::to_value(&questions).unwrap_or_default(),
        )?;
        write("questionnaire.raw.json", &raw)?;
        Ok(serde_json::json!({ "questions": questions.questions.len() }))
    }

    fn questionnaire_answers(root: &Path) -> Result<(serde_json::Value, String)> {
        let text =
            std::fs::read_to_string(root.join("questionnaire.answers.json")).map_err(|_| {
                CommandError::new(
                    "no_answers",
                    "the agent has not written questionnaire.answers.json yet",
                )
            })?;
        let file: serde_json::Value = serde_json::from_str(text.trim_start_matches('\u{feff}'))
            .map_err(|e| {
                CommandError::new("bad_answers", format!("questionnaire.answers.json: {e}"))
            })?;
        let notes = file
            .get("notes")
            .and_then(serde_json::Value::as_str)
            .unwrap_or("")
            .to_owned();
        let answers = file.get("answers").cloned().ok_or_else(|| {
            CommandError::new("bad_answers", "questionnaire.answers.json has no answers")
        })?;
        // Roblox refuses (400) answers to questions the chosen options never lead to.
        let questions = std::fs::read_to_string(root.join("questionnaire.questions.json"))
            .ok()
            .and_then(|text| serde_json::from_str::<serde_json::Value>(&text).ok());
        let answers = match questions {
            Some(questions) => reachable_answers(&questions, &answers),
            None => answers,
        };
        Ok((answers, notes))
    }

    /// The rating Roblox would give the agent's answers, and its notes for the creator.
    pub fn roblox_questionnaire_preview(
        &self,
        path: &Path,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        let universe = self.linked_universe(&root)?;
        let (answers, notes) = Self::questionnaire_answers(&root)?;
        let session = self.roblox_session()?;
        let seen = pilotblox_roblox::questionnaire::preview(
            &pilotblox_roblox::Web::new(transport, &session),
            universe,
            &answers,
        )
        .map_err(roblox_error)?;
        Ok(
            serde_json::json!({ "labels": seen.labels, "canSubmit": seen.can_submit, "notes": notes }),
        )
    }

    /// Sends the answers to the experience whose id the confirmation showed.
    pub fn roblox_questionnaire_submit(
        &self,
        path: &Path,
        confirmed_universe: u64,
        transport: &dyn pilotblox_roblox::WebTransport,
    ) -> Result<serde_json::Value> {
        let root = self.listed(path)?;
        let universe = self.linked_universe(&root)?;
        let (answers, _) = Self::questionnaire_answers(&root)?;
        let session = self.roblox_session()?;
        let id = pilotblox_roblox::questionnaire::submit(
            &pilotblox_roblox::Web::new(transport, &session),
            universe,
            &answers,
            pilotblox_roblox::WebConfirmation::confirmed_for(confirmed_universe),
        )
        .map_err(roblox_error)?;
        Ok(serde_json::json!({ "submissionId": id }))
    }

    fn linked_universe(&self, root: &Path) -> Result<u64> {
        ProjectSettings::load(root)?.universe_id.ok_or_else(|| {
            CommandError::new("no_ids", "the project has no Roblox experience id yet")
        })
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn checkout_urls() {
        use super::checkout_url_ok;
        assert!(checkout_url_ok(
            "https://sandbox-checkout.paddle.com/pay?_ptxn=txn_01h04vsbhqc62t8hmd4z3b578c"
        ));
        assert!(checkout_url_ok(
            "https://checkout.paddle.com/pay?lang=pt&_ptxn=txn_01abc"
        ));
        // Our site's checkout page (Paddle's default payment link).
        assert!(checkout_url_ok("https://pilotblox.com/?_ptxn=txn_01abc"));
        assert!(!checkout_url_ok(
            "https://pilotblox.com.evil.test/?_ptxn=txn_01abc"
        ));
        // Any other host, even a lookalike, is refused.
        assert!(!checkout_url_ok("https://devloop.test/pay?_ptxn=txn_01abc"));
        assert!(!checkout_url_ok(
            "https://checkout.paddle.com.evil.test/pay?_ptxn=txn_01abc"
        ));
        assert!(!checkout_url_ok("http://devloop.test/pay?_ptxn=txn_01abc"));
        assert!(!checkout_url_ok("https://devloop.test/pay"));
        assert!(!checkout_url_ok(
            "https://devloop.test/pay?_ptxn=txn_1 --flag"
        ));
        assert!(!checkout_url_ok(
            "https://devloop.test/\"&calc.exe&\"?_ptxn=txn_1"
        ));
        assert!(!checkout_url_ok(
            "file:///C:/Windows/System32/calc.exe?_ptxn=txn_1"
        ));
        assert!(!checkout_url_ok(&format!(
            "https://x.test/?_ptxn=txn_{}",
            "a".repeat(3000)
        )));
    }

    use std::fs;

    use pilotblox_roblox::MemoryStore;
    use tempfile::TempDir;

    use super::*;

    fn license(features: &[&str], exp: u64) -> crate::license::License {
        crate::license::License {
            v: 1,
            acc: "a".into(),
            dev: "d".into(),
            mach: None,
            plan: "creator".into(),
            features: features.iter().map(|f| (*f).to_owned()).collect(),
            iat: 0,
            exp,
        }
    }

    /// A backend with a valid license that has the agent (most tests act as a subscriber).
    fn backend(dir: &TempDir) -> Backend<MemoryStore> {
        let app = Backend::new(
            &dir.path().join("data"),
            MemoryStore::default(),
            PathBuf::from("missing-toolchain"),
        );
        app.set_license(Some(license(&["agent", "telemetry"], u64::MAX)));
        app
    }

    #[test]
    fn reader_mode_blocks_roblox_actions_but_not_files_or_git() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let project = app.create_project(dir.path(), "Reader Game").unwrap().path;
        app.set_agent_project(&project).unwrap();
        let net = OneAnswer(500, "{}", std::cell::RefCell::new(Vec::new()));
        let blocked = |app: &Backend<MemoryStore>| {
            let error = app
                .publish(&project, false, None, &net, &|_| {})
                .unwrap_err();
            error.code
        };
        // No license, a license without the agent, an expired one: reader.
        for (n, state) in [
            None,
            Some(license(&["telemetry"], u64::MAX)),
            Some(license(&["agent"], 1)),
        ]
        .into_iter()
        .enumerate()
        {
            app.set_license(state);
            assert_eq!(blocked(&app), "reader_mode");
            for tool in [
                "publish_place",
                "create_products",
                "rollback_live",
                "cloud_test",
            ] {
                let call = serde_json::json!({ "id": format!("c{n}-{tool}"), "tool": tool, "input": { "live": false } })
                    .to_string();
                let reply = app.answer_tool_call_with(&call, &net, Duration::ZERO, &|_| {});
                assert!(reply.contains("reader_mode"), "{reply}");
            }
            // Files and history still work in reader mode.
            assert!(app.history(&project, 10).is_ok());
            let list = serde_json::json!({ "id": format!("l{n}"), "tool": "list_dir", "input": { "path": "." } }).to_string();
            assert!(
                app.answer_tool_call_with(&list, &net, Duration::ZERO, &|_| {})
                    .contains("\"ok\":true")
            );
        }
        // With the agent, publish goes on to its own checks.
        app.set_license(Some(license(&["agent"], u64::MAX)));
        assert_eq!(blocked(&app), "no_ids");
    }

    #[test]
    fn ads_ceiling_is_kept_and_nothing_is_created_without_a_key() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let project = app.create_project(dir.path(), "Ads Game").unwrap().path;
        assert_eq!(app.ads_set_ceiling(&project, 12.345).unwrap(), 12.35);
        assert!(app.ads_set_ceiling(&project, -1.0).is_err());
        // Saving the ids from the Roblox card keeps the ceiling.
        app.save_project_settings(
            &project,
            ProjectSettings {
                universe_id: Some(111),
                place_id: Some(222),
                ads_daily_ceiling_cents: None,
                idea_id: None,
                audience: None,
            },
        )
        .unwrap();
        assert_eq!(
            ProjectSettings::load(&project)
                .unwrap()
                .ads_daily_ceiling_cents,
            Some(1235)
        );
        let net = OneAnswer(500, "{}", std::cell::RefCell::new(Vec::new()));
        let refused = app
            .ads_create(
                &project,
                "Launch",
                5.0,
                7,
                vec![1],
                "2026-12-01T00:00:00Z",
                "ADS_CREDIT",
                &net,
            )
            .unwrap_err();
        assert_eq!(refused.code, "no_key");
        assert!(net.2.borrow().is_empty());
        // Reader mode: no ads at all.
        app.set_license(None);
        assert_eq!(
            app.ads_set_status(&project, "c-1", false, &net)
                .unwrap_err()
                .code,
            "reader_mode"
        );
    }

    #[test]
    fn license_status_without_sign_in_is_reader() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let status = app.license_status(&OneAnswer(500, "{}", std::cell::RefCell::new(Vec::new())));
        assert_eq!(status.mode, "reader");
        assert_eq!(status.reason.as_deref(), Some("signed_out"));
        // The check replaced the test license: Roblox actions are blocked now.
        assert_eq!(app.require_full().unwrap_err().code, "reader_mode");
    }

    #[test]
    fn tests_approved_automatically_is_a_switch_off_by_default() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        assert!(!app.auto_tests_on());
        assert!(app.set_auto_tests(true).unwrap());
        assert!(app.auto_tests_on());
        assert!(!app.set_auto_tests(false).unwrap());
        assert!(!app.auto_tests_on());
    }

    #[test]
    fn projects_are_listed_and_only_listed_ones_are_touched() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let games = dir.path().join("games");
        fs::create_dir(&games).unwrap();

        let made = app.create_project(&games, "Fish Quest").unwrap();
        let rows = app.list_projects().unwrap();
        assert_eq!(rows.len(), 1);
        assert_eq!(
            (rows[0].name.as_str(), rows[0].exists, rows[0].uncommitted),
            ("Fish Quest", true, 0)
        );

        fs::write(
            made.path.join("src/shared/Config.luau"),
            "return { speed = 2 }\n",
        )
        .unwrap();
        assert_eq!(app.working_changes(&made.path).unwrap().len(), 1);
        assert_eq!(
            app.commit_changes(&made.path, "  ").unwrap_err().code,
            "empty_message"
        );
        let commit = app.commit_changes(&made.path, "Faster").unwrap().unwrap();
        assert_eq!(app.history(&made.path, 10).unwrap().len(), 2);
        assert_eq!(
            app.commit_diff(&made.path, &commit.id).unwrap().files.len(),
            1
        );
        app.revert_commit(&made.path, &commit.id).unwrap();
        assert_eq!(app.history(&made.path, 10).unwrap().len(), 3);

        // A project not in the list is refused, even if it is a real one.
        let stray = pilotblox_projects::create_project(&games, "Stray").unwrap();
        for error in [
            app.history(&stray.path, 1).unwrap_err(),
            app.commit_changes(&stray.path, "x").unwrap_err(),
            app.revert_commit(&stray.path, "abcd").unwrap_err(),
            app.run_checks(&stray.path).unwrap_err(),
        ] {
            assert_eq!(error.code, "not_listed");
        }

        // Adding it lists it; forgetting leaves the folder.
        app.add_project(&stray.path).unwrap();
        assert_eq!(app.list_projects().unwrap().len(), 2);
        assert!(app.forget_project(&stray.path).unwrap());
        assert!(stray.path.exists());
        assert_eq!(app.history(&stray.path, 1).unwrap_err().code, "not_listed");

        // A deleted folder stays listed, marked missing.
        fs::remove_dir_all(&made.path).unwrap();
        assert!(!app.list_projects().unwrap()[0].exists);
    }

    #[test]
    fn errors_carry_stable_codes() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        assert_eq!(
            app.create_project(dir.path(), "???").unwrap_err().code,
            "invalid_name"
        );
        assert_eq!(
            app.add_project(dir.path()).unwrap_err().code,
            "not_a_project"
        );
        assert_eq!(app.save_key("short").unwrap_err().code, "invalid_key");
        assert_eq!(
            app.check_key(&pilotblox_roblox::UreqTransport::new())
                .unwrap_err()
                .code,
            "no_key"
        );
    }

    #[test]
    fn code_screen_reads_saves_and_never_overwrites_a_newer_file() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let made = app.create_project(dir.path(), "Code Game").unwrap();
        let path = made.path.as_path();
        let files = app.project_files(path).unwrap();
        assert!(files.files.iter().any(|f| f.path == "default.project.json"));
        assert!(files.files.iter().all(|f| !f.path.starts_with(".git/")));

        let opened = app.read_project_file(path, "default.project.json").unwrap();
        let text = opened.text.clone().unwrap();
        let saved = app
            .write_project_file(
                path,
                "default.project.json",
                &format!("{text}\n"),
                Some(&opened.hash),
            )
            .unwrap();
        assert_ne!(saved.hash, opened.hash);
        // The editor still holds the old fingerprint: the newer file wins.
        let stale = app.write_project_file(path, "default.project.json", "{}", Some(&opened.hash));
        assert_eq!(stale.unwrap_err().code, "file_changed");
        // A new file needs no fingerprint; an existing one does.
        app.write_project_file(path, "src/New.luau", "return 1\n", None)
            .unwrap();
        assert_eq!(
            app.write_project_file(path, "src/New.luau", "x", None)
                .unwrap_err()
                .code,
            "file_changed"
        );
        for bad in ["../outside.txt", ".git/config", "C:/Windows/x"] {
            assert_eq!(
                app.write_project_file(path, bad, "x", None)
                    .unwrap_err()
                    .code,
                "invalid_path",
                "{bad}"
            );
            assert!(app.read_project_file(path, bad).is_err(), "{bad}");
        }
        assert_eq!(
            app.write_project_file(path, "pilotblox.json", "{}", None)
                .unwrap_err()
                .code,
            "protected_file"
        );

        let diff = app.working_diff(path).unwrap();
        assert_eq!(diff.len(), 2);
        assert_eq!(app.head_file(path, "src/New.luau").unwrap(), None);
        assert_eq!(
            app.head_file(path, "default.project.json")
                .unwrap()
                .as_deref(),
            Some(text.as_str())
        );
        app.discard_change(path, "src/New.luau").unwrap();
        app.discard_change(path, "default.project.json").unwrap();
        assert!(app.working_changes(path).unwrap().is_empty());
    }

    #[test]
    fn generated_images_land_only_in_assets_as_png() {
        use base64::Engine as _;
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let made = app.create_project(dir.path(), "Pictures").unwrap();
        let path = made.path.as_path();
        let png =
            base64::engine::general_purpose::STANDARD.encode(b"\x89PNG\r\n\x1a\nrest-of-image");
        assert_eq!(
            app.save_project_image(path, "assets/icon-ai.png", &png)
                .unwrap(),
            "assets/icon-ai.png"
        );
        assert!(made.path.join("assets/icon-ai.png").is_file());
        for bad in [
            "src/icon.png",
            "assets/sub/icon.png",
            "assets/icon.txt",
            "../assets/icon.png",
            "assets/../x.png",
        ] {
            assert_eq!(
                app.save_project_image(path, bad, &png).unwrap_err().code,
                "invalid_path",
                "{bad}"
            );
        }
        let text = base64::engine::general_purpose::STANDARD.encode(b"not a picture");
        assert_eq!(
            app.save_project_image(path, "assets/x.png", &text)
                .unwrap_err()
                .code,
            "not_png"
        );
        assert_eq!(
            app.save_project_image(path, "assets/x.png", "%%%")
                .unwrap_err()
                .code,
            "not_png"
        );
    }

    #[test]
    fn repository_settings_and_token_stay_out_of_answers() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let made = app.create_project(dir.path(), "Synced").unwrap();
        let path = made.path.as_path();
        assert_eq!(app.repo_remote(path).unwrap().url, None);
        assert_eq!(app.sync_repo(path, true).unwrap(), None);
        assert_eq!(app.sync_repo(path, false).unwrap_err().code, "no_remote");
        assert_eq!(
            app.set_repo_remote(path, Some("http://github.com/a/b"), true)
                .unwrap_err()
                .code,
            "bad_remote_url"
        );
        let set = app
            .set_repo_remote(path, Some("https://github.com/ana/synced.git"), true)
            .unwrap();
        assert!(set.auto_sync && set.ahead >= 1);

        assert_eq!(
            app.save_git_token("short").unwrap_err().code,
            "invalid_git_token"
        );
        let saved = app
            .save_git_token("ghp_abcdefghijklmnopqrstuvwxyz0123")
            .unwrap();
        assert_eq!(saved.hint.as_deref(), Some("…0123"));
        let json = serde_json::to_string(&app.git_token_status().unwrap()).unwrap();
        assert!(!json.contains("ghp_abc"), "{json}");
        assert!(!app.forget_git_token().unwrap().saved);
    }

    #[test]
    fn key_status_never_returns_the_key() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        assert_eq!(
            app.key_status().unwrap(),
            KeyStatus {
                saved: false,
                hint: None
            }
        );
        let saved = app.save_key("abcdefghij0123456789-WXYZ").unwrap();
        assert_eq!(
            saved,
            KeyStatus {
                saved: true,
                hint: Some("…WXYZ".into())
            }
        );
        let json = serde_json::to_string(&app.key_status().unwrap()).unwrap();
        assert!(!json.contains("abcdefghij"), "{json}");
        assert!(!app.forget_key().unwrap().saved);
    }

    /// Answers every request with one scripted response and records URLs.
    struct OneAnswer(u16, &'static str, std::cell::RefCell<Vec<String>>);

    impl Transport for OneAnswer {
        fn send(
            &self,
            request: &pilotblox_roblox::http::Request<'_>,
        ) -> std::result::Result<pilotblox_roblox::http::Response, pilotblox_roblox::http::HttpError>
        {
            self.2.borrow_mut().push(request.url.to_owned());
            Ok(pilotblox_roblox::http::Response {
                status: self.0,
                body: self.1.to_owned(),
            })
        }
    }

    #[test]
    fn publish_needs_ids_key_and_confirmation_then_builds_and_sends() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let made = app.create_project(dir.path(), "Pub").unwrap();
        let roblox = OneAnswer(200, r#"{"versionNumber": 9}"#, Default::default());
        let publish = |live, confirmed| app.publish(&made.path, live, confirmed, &roblox, &|_| {});

        assert_eq!(publish(false, None).unwrap_err().code, "no_ids");
        let ids = ProjectSettings {
            universe_id: Some(111),
            place_id: Some(222),
            ads_daily_ceiling_cents: None,
            idea_id: None,
            audience: None,
        };
        assert_eq!(
            app.save_project_settings(&made.path, ids.clone()).unwrap(),
            ids
        );
        assert_eq!(app.project_settings(&made.path).unwrap(), ids);
        // The idea link goes into the game's file and survives the ids form saving again.
        let idea = "6f1c2d3e-0000-4000-8000-000000000001";
        assert_eq!(
            app.link_idea(&made.path, "../x").unwrap_err().code,
            "bad_input"
        );
        app.link_idea(&made.path, idea).unwrap();
        let kept = app.save_project_settings(&made.path, ids.clone()).unwrap();
        assert_eq!(kept.idea_id.as_deref(), Some(idea));
        assert_eq!(kept.universe_id, Some(111));
        // The players the game is for: spaces folded, kept by the ids form, cleared when empty.
        let set = app
            .set_project_audience(
                &made.path,
                "  9 a 12 anos,
 gostam de pets ",
            )
            .unwrap();
        assert_eq!(set.audience.as_deref(), Some("9 a 12 anos, gostam de pets"));
        assert_eq!(
            app.set_project_audience(&made.path, &"x".repeat(201))
                .unwrap_err()
                .code,
            "bad_input"
        );
        let kept = app.save_project_settings(&made.path, ids.clone()).unwrap();
        assert_eq!(
            kept.audience.as_deref(),
            Some("9 a 12 anos, gostam de pets")
        );
        assert_eq!(
            app.set_project_audience(&made.path, " ").unwrap().audience,
            None
        );
        assert_eq!(publish(false, None).unwrap_err().code, "no_key");
        app.save_key("abcdefghij0123456789-WXYZ").unwrap();

        let saved = publish(false, None).unwrap();
        assert_eq!((saved.version_number, saved.live), (9, false));
        assert!(made.path.join("build/pub.rbxl").is_file());
        let first = roblox.2.borrow()[0].clone();
        assert!(
            first.ends_with("/universes/v1/111/places/222/versions?versionType=Saved"),
            "{first}"
        );

        assert_eq!(publish(true, None).unwrap_err().code, "not_confirmed");
        assert_eq!(publish(true, Some(999)).unwrap_err().code, "not_confirmed");
        assert!(publish(true, Some(222)).unwrap().live);
        assert!(
            roblox
                .2
                .borrow()
                .last()
                .unwrap()
                .ends_with("versionType=Published")
        );
        assert_eq!(
            roblox.2.borrow().len(),
            2,
            "refused attempts never reach Roblox"
        );

        let forbidden = OneAnswer(
            403,
            r#"{"message":"Scope not authorized"}"#,
            Default::default(),
        );
        assert_eq!(
            app.publish(&made.path, false, None, &forbidden, &|_| {})
                .unwrap_err()
                .code,
            "publish_not_allowed"
        );
        fs::write(made.path.join("default.project.json"), "{ broken").unwrap();
        assert_eq!(publish(false, None).unwrap_err().code, "build_failed");
    }

    #[test]
    fn agent_tools_act_only_on_a_listed_project() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let call = r#"{"id":"1","tool":"list_dir","input":{"path":""}}"#;
        let before: serde_json::Value = serde_json::from_str(&app.answer_tool_call(call)).unwrap();
        assert_eq!(before["error"]["code"], "no_project");

        let stray = pilotblox_projects::create_project(dir.path(), "Stray").unwrap();
        assert_eq!(
            app.set_agent_project(&stray.path).unwrap_err().code,
            "not_listed"
        );
        let made = app.create_project(dir.path(), "Agent").unwrap();
        app.set_agent_project(&made.path).unwrap();
        let after: serde_json::Value = serde_json::from_str(&app.answer_tool_call(call)).unwrap();
        let names: Vec<&str> = after["output"]["entries"]
            .as_array()
            .unwrap()
            .iter()
            .map(|e| e["name"].as_str().unwrap())
            .collect();
        assert!(names.contains(&"default.project.json"), "{names:?}");
    }

    #[test]
    fn external_tools_wait_for_the_creator() {
        static CALLS: std::sync::atomic::AtomicU32 = std::sync::atomic::AtomicU32::new(0);
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let made = app.create_project(dir.path(), "Ext").unwrap();
        app.save_project_settings(
            &made.path,
            ProjectSettings {
                universe_id: Some(111),
                place_id: Some(222),
                ads_daily_ceiling_cents: None,
                idea_id: None,
                audience: None,
            },
        )
        .unwrap();
        app.save_key("abcdefghij0123456789-WXYZ").unwrap();
        app.set_agent_project(&made.path).unwrap();
        let roblox = OneAnswer(200, r#"{"versionNumber": 5}"#, Default::default());
        let call = |live: bool| {
            // Every call gets its own id, as the server does (repeated ids are answered from memory).
            let n = CALLS.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
            serde_json::json!({ "id": format!("p{n}"), "tool": "publish_place", "input": { "live": live, "reason": "new fish" } }).to_string()
        };

        let answer = |live: bool, decision: Option<bool>| -> serde_json::Value {
            std::thread::scope(|scope| {
                if let Some(approve) = decision {
                    let app = &app;
                    scope.spawn(move || {
                        loop {
                            if let Some(pending) = app.pending_approval() {
                                assert_eq!(pending.reason, "new fish");
                                assert!(pending.details[0].contains("place 222"));
                                app.decide_approval(pending.id, approve);
                                return;
                            }
                            std::thread::sleep(Duration::from_millis(5));
                        }
                    });
                }
                let wait = if decision.is_some() {
                    Duration::from_secs(10)
                } else {
                    Duration::from_millis(50)
                };
                serde_json::from_str(&app.answer_tool_call_with(
                    &call(live),
                    &roblox,
                    wait,
                    &|_| {},
                ))
                .unwrap()
            })
        };

        assert_eq!(answer(true, Some(false))["error"]["code"], "declined");
        assert_eq!(answer(false, None)["error"]["code"], "no_answer");
        assert!(
            roblox.2.borrow().is_empty(),
            "nothing reached Roblox without a yes"
        );

        let saved = answer(false, Some(true));
        assert_eq!(saved["output"]["version_number"], 5);
        assert!(roblox.2.borrow()[0].ends_with("versionType=Saved"));
        let live = answer(true, Some(true));
        assert_eq!(live["output"]["live"], true);
        assert!(roblox.2.borrow()[1].ends_with("versionType=Published"));

        // File tools still go straight to the project.
        let listed: serde_json::Value = serde_json::from_str(&app.answer_tool_call_with(
            r#"{"id":"l","tool":"list_dir","input":{"path":""}}"#,
            &roblox,
            Duration::ZERO,
            &|_| {},
        ))
        .unwrap();
        assert_eq!(listed["ok"], true);
    }

    #[test]
    fn a_repeated_call_id_is_answered_without_running_again() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let made = app.create_project(dir.path(), "Once").unwrap();
        app.set_agent_project(&made.path).unwrap();
        let config = made.path.join("src/shared/Config.luau");
        fs::write(&config, "speed = 1\n").unwrap();
        let edit = r#"{"id":"toolu_7","tool":"edit_file","input":{"path":"src/shared/Config.luau","old_text":"speed = 1","new_text":"speed = 2"}}"#;
        let roblox = OneAnswer(500, "{}", Default::default());
        let first = app.answer_tool_call_with(edit, &roblox, Duration::ZERO, &|_| {});
        // The connection dropped before the server got the answer; it sends the same call again.
        let again = app.answer_tool_call_with(edit, &roblox, Duration::ZERO, &|_| {});
        assert_eq!(first, again);
        assert!(first.contains(r#""ok":true"#), "{first}");
        assert_eq!(fs::read_to_string(&config).unwrap(), "speed = 2\n");
        // A different id is a new call (and fails: the text is gone).
        let other = app.answer_tool_call_with(
            &edit.replace("toolu_7", "toolu_8"),
            &roblox,
            Duration::ZERO,
            &|_| {},
        );
        assert!(other.contains("no_match"), "{other}");
        // Nothing was committed by the edits: the history ends at the project's creation.
        assert_eq!(app.history(&made.path, 10).unwrap().len(), 1);
    }

    /// Two games at once: each call names its game and acts there, whatever
    /// game is open on screen; calls without one keep using the open game.
    #[test]
    fn a_call_naming_its_game_acts_on_that_game() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let first = app.create_project(dir.path(), "First").unwrap();
        let second = app.create_project(dir.path(), "Second").unwrap();
        app.set_agent_project(&first.path).unwrap();
        let roblox = OneAnswer(500, "{}", Default::default());
        let write = |id: &str, text: &str| {
            format!(
                r#"{{"id":"{id}","tool":"write_file","input":{{"path":"note.txt","content":"{text}"}}}}"#
            )
        };
        let named = with_project(
            &write("w1", "second"),
            &Backend::<MemoryStore>::project_id(&second.path),
        );
        let reply = app.answer_tool_call_with(&named, &roblox, Duration::ZERO, &|_| {});
        assert!(reply.contains(r#""ok":true"#), "{reply}");
        assert_eq!(
            fs::read_to_string(second.path.join("note.txt")).unwrap(),
            "second"
        );
        assert!(!first.path.join("note.txt").exists());

        let open =
            app.answer_tool_call_with(&write("w2", "first"), &roblox, Duration::ZERO, &|_| {});
        assert!(open.contains(r#""ok":true"#), "{open}");
        assert_eq!(
            fs::read_to_string(first.path.join("note.txt")).unwrap(),
            "first"
        );

        let unknown = with_project(&write("w3", "x"), "00ff00ff00ff00ff");
        let reply = app.answer_tool_call_with(&unknown, &roblox, Duration::ZERO, &|_| {});
        assert!(!reply.contains(r#""ok":true"#), "{reply}");
    }

    #[test]
    fn checks_run_in_order_on_a_listed_project() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let made = app.create_project(dir.path(), "Checked").unwrap();
        let steps = app.run_checks(&made.path).unwrap();
        let kinds: Vec<String> = steps
            .iter()
            .map(|s| {
                serde_json::to_value(s.kind)
                    .unwrap()
                    .as_str()
                    .unwrap()
                    .to_owned()
            })
            .collect();
        assert_eq!(kinds, ["build", "format", "lint", "test"]);
        assert!(made.path.join("build/checked.rbxl").is_file());
        assert!(
            app.working_changes(&made.path).unwrap().is_empty(),
            "the built place is ignored by git"
        );
    }

    #[test]
    fn live_builds_are_kept_per_project_and_a_rollback_needs_one_and_an_approval() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let made = app.create_project(dir.path(), "Roll").unwrap();
        let place = dir.path().join("built.rbxl");
        fs::write(&place, b"build").unwrap();
        for version in 1..=7 {
            app.keep_live_build(&made.path, &place, version);
        }
        let live = app.live_dir(&made.path);
        assert!(
            live.starts_with(dir.path().join("data")),
            "kept in app data, not in the project"
        );
        let mut kept: Vec<String> = fs::read_dir(&live)
            .unwrap()
            .map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
            .collect();
        kept.sort();
        assert_eq!(
            kept,
            ["v3.rbxl", "v4.rbxl", "v5.rbxl", "v6.rbxl", "v7.rbxl"]
        );

        app.set_agent_project(&made.path).unwrap();
        let net = OneAnswer(500, "{}", Default::default());
        let rollback = |version: u64| -> serde_json::Value {
            let raw = serde_json::json!({ "id": format!("r{version}"), "tool": "rollback_live", "input": { "projectId": "x", "version": version, "reason": "errors went up" } });
            serde_json::from_str(&app.answer_tool_call_with(
                &raw.to_string(),
                &net,
                Duration::from_millis(30),
                &|_| {},
            ))
            .unwrap()
        };
        assert_eq!(rollback(1)["error"]["code"], "no_build");
        assert_eq!(rollback(6)["error"]["code"], "no_ids");
        app.save_project_settings(
            &made.path,
            ProjectSettings {
                universe_id: Some(111),
                place_id: Some(222),
                ads_daily_ceiling_cents: None,
                idea_id: None,
                audience: None,
            },
        )
        .unwrap();
        // Nobody clicked: the rollback is a live publish, so it waits for approval and gives up.
        assert_eq!(rollback(7)["error"]["code"], "no_answer");
        assert!(
            net.2.borrow().is_empty(),
            "nothing reached Roblox without a yes"
        );
    }

    #[test]
    fn idea_request_trims_and_limits_the_theme() {
        type B = Backend<MemoryStore>;
        assert_eq!(
            B::idea_request("  ", "pt").unwrap(),
            serde_json::json!({ "language": "pt" })
        );
        assert_eq!(
            B::idea_request(" fishing with friends ", "xx").unwrap(),
            serde_json::json!({ "theme": "fishing with friends", "language": "en" })
        );
        assert_eq!(
            B::idea_request(&"é".repeat(500), "zh").unwrap()["theme"]
                .as_str()
                .map(|s| s.chars().count()),
            Some(500)
        );
        assert_eq!(
            B::idea_request(&"a".repeat(501), "en").unwrap_err().code,
            "invalid_theme"
        );
    }

    #[test]
    fn spend_limits_go_to_the_server_in_camel_case() {
        let limits = SpendLimits {
            session_usd: 0.5,
            daily_usd: 2.0,
            monthly_usd: 20.0,
        };
        assert_eq!(
            serde_json::to_value(limits).unwrap(),
            serde_json::json!({ "sessionUsd": 0.5, "dailyUsd": 2.0, "monthlyUsd": 20.0 })
        );
        let back: SpendLimits = serde_json::from_value(
            serde_json::json!({ "sessionUsd": 1, "dailyUsd": 3, "monthlyUsd": 30 }),
        )
        .unwrap();
        assert_eq!(back.monthly_usd, 30.0);
    }

    #[test]
    fn a_scheduled_run_opens_its_game_by_id_without_a_project_chosen() {
        let dir = TempDir::new().unwrap();
        let app = backend(&dir);
        let games = dir.path().join("games");
        fs::create_dir_all(&games).unwrap();
        let made = app.create_project(&games, "Night Fish").unwrap();
        let id = Backend::<MemoryStore>::project_id(&made.path);
        assert_eq!(id.len(), 32);
        assert!(id.chars().all(|c| c.is_ascii_hexdigit()));
        assert_eq!(id, Backend::<MemoryStore>::project_id(&made.path));
        let net = OneAnswer(500, "{}", Default::default());
        let ask = |project: &str| -> serde_json::Value {
            let raw = serde_json::json!({ "id": "s", "tool": "select_project", "input": { "projectId": project } });
            serde_json::from_str(&app.answer_tool_call_with(
                &raw.to_string(),
                &net,
                Duration::ZERO,
                &|_| {},
            ))
            .unwrap()
        };

        assert_eq!(ask(&"0".repeat(32))["error"]["code"], "unknown_project");
        let opened = ask(&id);
        assert_eq!(opened["ok"], true);
        assert_eq!(opened["output"]["name"], "Night Fish");
        // The agent now works in that game.
        let listed: serde_json::Value = serde_json::from_str(&app.answer_tool_call_with(
            r#"{"id":"l","tool":"list_dir","input":{"path":""}}"#,
            &net,
            Duration::ZERO,
            &|_| {},
        ))
        .unwrap();
        assert_eq!(listed["ok"], true);
        assert!(net.2.borrow().is_empty(), "no network for local tools");
    }
}

/// Fills a data folder with a demo project for screenshots of the app:
/// `DEVLOOP_DEMO_DATA_DIR=<app data> DEVLOOP_DEMO_PARENT=<folder> cargo test -p pilotblox-app seed_demo -- --ignored`
#[cfg(test)]
mod demo {
    use std::fs;

    use pilotblox_roblox::MemoryStore;

    use super::*;

    #[test]
    #[ignore = "writes into the folders named by DEVLOOP_DEMO_DATA_DIR and DEVLOOP_DEMO_PARENT"]
    fn seed_demo() {
        let (Ok(data), Ok(parent)) = (
            std::env::var("DEVLOOP_DEMO_DATA_DIR"),
            std::env::var("DEVLOOP_DEMO_PARENT"),
        ) else {
            return;
        };
        let app = Backend::new(Path::new(&data), MemoryStore::default(), PathBuf::new());
        let made = app
            .create_project(Path::new(&parent), "Fish Quest")
            .unwrap();
        let config = made.path.join("src/shared/Config.luau");
        fs::write(
            &config,
            "local Config = {}\n\nConfig.reelSpeed = 2\nConfig.maxFish = 5\n\nreturn Config\n",
        )
        .unwrap();
        app.commit_changes(&made.path, "Cycle 1: faster reeling")
            .unwrap();
        fs::write(made.path.join("src/server/Fishing.server.luau"), "local Config = require(game.ReplicatedStorage.Shared.Config)\nprint(\"fishing ready\", Config.maxFish)\n").unwrap();
        app.commit_changes(&made.path, "Cycle 2: fishing server script")
            .unwrap();
        fs::write(
            &config,
            "local Config = {}\n\nConfig.reelSpeed = 3\nConfig.maxFish = 5\n\nreturn Config\n",
        )
        .unwrap();
    }
}
