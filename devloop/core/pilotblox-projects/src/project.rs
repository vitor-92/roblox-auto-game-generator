use std::fs;
use std::path::{Path, PathBuf};

use serde::Serialize;

use crate::error::{ProjectError, Result};
use crate::repo::{CommitSummary, Repo};
use crate::template::{TEMPLATE_FILES, render};

/// The Rojo project file that marks a folder as a game project.
pub const PROJECT_FILE: &str = "default.project.json";

/// What the app shows about one project.
#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct ProjectInfo {
    /// The `name` in `default.project.json`, or the folder name.
    pub name: String,
    pub path: PathBuf,
    pub last_commit: Option<CommitSummary>,
    /// Files changed since the last commit.
    pub uncommitted: usize,
}

/// Folder name for a display name: lowercase ASCII letters and digits,
/// other runs of characters become one `-`. At most 50 characters.
pub fn folder_name(display_name: &str) -> Result<String> {
    let mut out = String::new();
    for c in display_name.trim().chars() {
        if c.is_ascii_alphanumeric() {
            out.push(c.to_ascii_lowercase());
        } else if !out.is_empty() && !out.ends_with('-') {
            out.push('-');
        }
    }
    let out = out.trim_end_matches('-').to_owned();
    if out.is_empty() || out.len() > 50 {
        return Err(ProjectError::InvalidName);
    }
    Ok(out)
}

/// Creates `<parent>/<folder_name(name)>` from the template, starts its git
/// repository and makes the first commit.
pub fn create_project(parent: &Path, name: &str) -> Result<ProjectInfo> {
    let name = name.trim();
    let folder = folder_name(name)?;
    if !parent.is_dir() {
        return Err(ProjectError::NotFound(parent.to_path_buf()));
    }
    let root = parent.join(folder);
    if root.exists() {
        return Err(ProjectError::AlreadyExists(root));
    }
    // A new project inside someone's repository would be swallowed by it.
    if let Some(outer) = Repo::enclosing_repository(parent) {
        return Err(ProjectError::InsideOtherRepository {
            path: root,
            repo: outer,
        });
    }

    fs::create_dir(&root)?;
    let written = write_template(&root, name);
    if let Err(error) = written {
        // Leave nothing half-made behind.
        let _ = fs::remove_dir_all(&root);
        return Err(error);
    }
    let repo = Repo::init(&root)?;
    repo.commit_all("Create project")?;
    describe(&root, &repo)
}

fn write_template(root: &Path, name: &str) -> Result<()> {
    for (relative, contents) in TEMPLATE_FILES {
        let path = root.join(relative);
        if let Some(dir) = path.parent() {
            fs::create_dir_all(dir)?;
        }
        fs::write(path, render(contents, name))?;
    }
    Ok(())
}

/// Opens an existing game project. A project without git gets a repository
/// and a first commit of its current files; one inside another repository
/// is refused, because its history belongs to that repository.
pub fn open_project(path: &Path) -> Result<ProjectInfo> {
    if !path.is_dir() {
        return Err(ProjectError::NotFound(path.to_path_buf()));
    }
    let root = path.canonicalize()?;
    if !root.join(PROJECT_FILE).is_file() {
        return Err(ProjectError::NotAProject(root));
    }
    let repo = match Repo::open(&root)? {
        Some(repo) => repo,
        None => {
            if let Some(outer) = Repo::enclosing_repository(&root) {
                return Err(ProjectError::InsideOtherRepository {
                    path: root,
                    repo: outer,
                });
            }
            let repo = Repo::init(&root)?;
            repo.commit_all("Start tracking with PilotBlox")?;
            repo
        }
    };
    describe(&root, &repo)
}

fn describe(root: &Path, repo: &Repo) -> Result<ProjectInfo> {
    Ok(ProjectInfo {
        name: project_name(root),
        path: root.to_path_buf(),
        last_commit: repo.history(1)?.into_iter().next(),
        uncommitted: repo.working_changes()?.len(),
    })
}

/// The `name` field of the project file, falling back to the folder name.
fn project_name(root: &Path) -> String {
    let from_file = fs::read_to_string(root.join(PROJECT_FILE))
        .ok()
        .and_then(|text| serde_json::from_str::<serde_json::Value>(&text).ok())
        .and_then(|value| value.get("name")?.as_str().map(str::to_owned))
        .filter(|name| !name.trim().is_empty());
    from_file.unwrap_or_else(|| {
        root.file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_default()
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn folder_names() {
        assert_eq!(folder_name("Bait Buddy").unwrap(), "bait-buddy");
        assert_eq!(folder_name("  Fish!! Quest 2 ").unwrap(), "fish-quest-2");
        assert_eq!(folder_name("Pêche").unwrap(), "p-che");
        assert!(matches!(folder_name("!!!"), Err(ProjectError::InvalidName)));
        assert!(matches!(folder_name(""), Err(ProjectError::InvalidName)));
        assert!(folder_name(&"a".repeat(51)).is_err());
        assert!(folder_name(&"a".repeat(50)).is_ok());
    }
}
