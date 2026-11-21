use std::path::PathBuf;

/// Everything that can go wrong with a project. Messages are plain English;
/// the interface maps the variant to translated text.
#[derive(Debug, thiserror::Error)]
pub enum ProjectError {
    #[error("project name must have 1 to 50 letters or digits")]
    InvalidName,
    #[error("a folder named {0} already exists")]
    AlreadyExists(PathBuf),
    #[error("folder not found: {0}")]
    NotFound(PathBuf),
    #[error("{0} has no default.project.json, so it is not a Rojo game project")]
    NotAProject(PathBuf),
    #[error(
        "{path} is inside another git repository ({repo}); open the repository's own folder or move the project out"
    )]
    InsideOtherRepository { path: PathBuf, repo: PathBuf },
    #[error("there are uncommitted changes; commit or discard them first")]
    DirtyWorkingTree,
    #[error("commit not found: {0}")]
    CommitNotFound(String),
    #[error("the project's first commit cannot be reverted")]
    FirstCommit,
    #[error("merge commits cannot be reverted here")]
    MergeCommit,
    #[error("reverting this commit conflicts with later changes to: {}", .0.join(", "))]
    RevertConflict(Vec<String>),
    #[error("the repository has no commits yet")]
    EmptyHistory,
    #[error("pilotblox.json is invalid: {0}")]
    BadSettings(String),
    #[error("project list file is invalid: {0}")]
    BadRegistry(String),
    #[error("the repository address must start with https:// and have no user or password in it")]
    BadRemoteUrl,
    #[error("no repository is set for this project")]
    NoRemote,
    #[error("the repository refused the access token")]
    RemoteAuth,
    #[error("the repository could not be reached: {0}")]
    RemoteUnreachable(String),
    #[error("the repository refused the update: {0}")]
    RemoteRejected(String),
    #[error(
        "this project and the repository have different changes; they cannot be combined automatically"
    )]
    Diverged,
    #[error("git: {0}")]
    Git(#[from] git2::Error),
    #[error("i/o: {0}")]
    Io(#[from] std::io::Error),
}

pub type Result<T> = std::result::Result<T, ProjectError>;
