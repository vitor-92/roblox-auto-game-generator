//! What the app's screens can ask the core to do, as plain functions over
//! a [`Backend`] so they are tested without a window. The Tauri commands in
//! `lib.rs` are thin wrappers.
//!
//! Every operation on an existing project requires its folder to be in the
//! project list: the web view never gets to name an arbitrary folder for a
//! commit or a revert. Errors cross to the interface as `{code, message}`.

use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use devloop_projects::{
    CommitDiff, CommitSummary, ProjectError, ProjectInfo, Registry, RegistryEntry, Repo,
    WorkingChange,
};
use devloop_roblox::{KeyReport, SecretStore, Transport, Vault, VaultError, check_key};
use devloop_toolchain::checks::{StepReport, check_build, check_format, check_tests};
use devloop_toolchain::lint::check_lint;
use serde::Serialize;

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct CommandError {
    pub code: &'static str,
    pub message: String,
}

impl CommandError {
    fn new(code: &'static str, message: impl ToString) -> Self {
        Self {
            code,
            message: message.to_string(),
        }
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

/// Whether a key is saved, without the key.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct KeyStatus {
    pub saved: bool,
    /// Last 4 characters, to tell keys apart.
    pub hint: Option<String>,
}

pub struct Backend<S: SecretStore> {
    registry_file: PathBuf,
    vault: Vault<S>,
    /// The `devloop-toolchain` binary that runs Luau tests.
    toolchain_exe: PathBuf,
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
            registry_file: data_dir.join("projects.json"),
            vault: Vault::new(store),
            toolchain_exe,
        }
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
        let info = devloop_projects::create_project(parent, name)?;
        self.remember(&info)?;
        Ok(info)
    }

    pub fn add_project(&self, path: &Path) -> Result<ProjectInfo> {
        let info = devloop_projects::open_project(path)?;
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
}

#[cfg(test)]
mod tests {
    use std::fs;

    use devloop_roblox::MemoryStore;
    use tempfile::TempDir;

    use super::*;

    fn backend(dir: &TempDir) -> Backend<MemoryStore> {
        Backend::new(
            &dir.path().join("data"),
            MemoryStore::default(),
            PathBuf::from("missing-toolchain"),
        )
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
        let stray = devloop_projects::create_project(&games, "Stray").unwrap();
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
            app.check_key(&devloop_roblox::UreqTransport::new())
                .unwrap_err()
                .code,
            "no_key"
        );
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
}

/// Fills a data folder with a demo project for screenshots of the app:
/// `DEVLOOP_DEMO_DATA_DIR=<app data> DEVLOOP_DEMO_PARENT=<folder> cargo test -p devloop-app seed_demo -- --ignored`
#[cfg(test)]
mod demo {
    use std::fs;

    use devloop_roblox::MemoryStore;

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
