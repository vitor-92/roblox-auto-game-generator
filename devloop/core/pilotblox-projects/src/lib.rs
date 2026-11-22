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
mod files;
mod project;
mod registry;
pub mod remote;
mod repo;
mod settings;
mod template;

pub use error::{ProjectError, Result};
pub use files::{
    FileEntry, FileList, FileText, MAX_TEXT_BYTES, as_text as files_as_text, fingerprint,
    list_files, read_file,
};
pub use project::{PROJECT_FILE, ProjectInfo, create_project, folder_name, open_project};
pub use registry::{Registry, RegistryEntry};
pub use repo::{
    ChangeKind, CommitDiff, CommitSummary, FileChange, MAX_PATCH_BYTES, Repo, WorkingChange,
};
pub use settings::{ProjectSettings, SETTINGS_FILE, valid_idea_id};
pub use template::TEMPLATE_FILES;
