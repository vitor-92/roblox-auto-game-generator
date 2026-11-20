//! Game projects on the creator's machine.
//!
//! A project is a folder with a Rojo project file (`default.project.json`)
//! and its own git repository, managed through the embedded libgit2 so the
//! creator does not need git installed. Every agent cycle becomes a commit;
//! the app shows the history, the diff of each commit and can revert one.
//!
//! The list of projects the app knows about is a small JSON file in the
//! app's data folder ([`Registry`]); projects themselves can live anywhere.

mod error;
mod project;
mod registry;
mod repo;
mod settings;
mod template;

pub use error::{ProjectError, Result};
pub use project::{PROJECT_FILE, ProjectInfo, create_project, folder_name, open_project};
pub use registry::{Registry, RegistryEntry};
pub use repo::{
    ChangeKind, CommitDiff, CommitSummary, FileChange, MAX_PATCH_BYTES, Repo, WorkingChange,
};
pub use settings::{ProjectSettings, SETTINGS_FILE};
pub use template::TEMPLATE_FILES;
