//! The project folder and the only way to turn a path from the server into a
//! real file path. Every remote tool goes through [`ProjectRoot::resolve`].

use std::path::{Component, Path, PathBuf};
use thiserror::Error;

#[derive(Debug, Error, PartialEq, Eq)]
pub enum PathError {
    #[error("path is empty")]
    Empty,
    #[error("path must be relative to the project: {0}")]
    NotRelative(String),
    #[error("path may not contain '..': {0}")]
    ParentDir(String),
    #[error("path may not touch the .git folder: {0}")]
    GitDir(String),
    #[error("path leaves the project folder: {0}")]
    OutsideProject(String),
    #[error("file not found: {0}")]
    NotFound(String),
    #[error("project folder not found: {0}")]
    BadRoot(String),
}

/// Checks the shape of a path sent by the server, without touching the disk:
/// relative, no `..`, no drive or root, no `.git`, no NUL. Pure, for tests.
pub fn check_relative(path: &str) -> Result<PathBuf, PathError> {
    if path.trim().is_empty() {
        return Err(PathError::Empty);
    }
    if path.contains('\0') {
        return Err(PathError::NotRelative(path.into()));
    }
    // Backslashes are separators on Windows only; treat them as such everywhere
    // so a path means the same thing on every platform.
    let normalized = path.replace('\\', "/");
    let candidate = PathBuf::from(&normalized);
    let mut clean = PathBuf::new();
    for component in candidate.components() {
        match component {
            Component::Normal(part) => {
                if part.eq_ignore_ascii_case(".git") {
                    return Err(PathError::GitDir(path.into()));
                }
                clean.push(part);
            }
            Component::CurDir => {}
            Component::ParentDir => return Err(PathError::ParentDir(path.into())),
            Component::RootDir | Component::Prefix(_) => {
                return Err(PathError::NotRelative(path.into()));
            }
        }
    }
    // "C:foo" has no root but a drive prefix; on Unix it is a normal name,
    // but a colon in a project path is never legitimate.
    if normalized.contains(':') {
        return Err(PathError::NotRelative(path.into()));
    }
    if clean.as_os_str().is_empty() {
        return Err(PathError::Empty);
    }
    Ok(clean)
}

/// A project folder, canonicalized once.
#[derive(Debug, Clone)]
pub struct ProjectRoot {
    root: PathBuf,
}

impl ProjectRoot {
    pub fn new(path: &Path) -> Result<Self, PathError> {
        let root = path
            .canonicalize()
            .map_err(|_| PathError::BadRoot(path.display().to_string()))?;
        if !root.is_dir() {
            return Err(PathError::BadRoot(path.display().to_string()));
        }
        Ok(Self { root })
    }

    pub fn path(&self) -> &Path {
        &self.root
    }

    /// Real path of an existing file inside the project. Symbolic links that
    /// lead outside are refused because the check runs on the canonical path.
    pub fn resolve_existing(&self, path: &str) -> Result<PathBuf, PathError> {
        let relative = check_relative(path)?;
        let joined = self.root.join(relative);
        let real = joined
            .canonicalize()
            .map_err(|_| PathError::NotFound(path.into()))?;
        if !real.starts_with(&self.root) {
            return Err(PathError::OutsideProject(path.into()));
        }
        Ok(real)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn accepts_plain_relative_paths() {
        assert_eq!(
            check_relative("src/a.luau").unwrap(),
            PathBuf::from("src/a.luau")
        );
        assert_eq!(
            check_relative("./src/a.luau").unwrap(),
            PathBuf::from("src/a.luau")
        );
        assert_eq!(
            check_relative("src\\a.luau").unwrap(),
            PathBuf::from("src/a.luau")
        );
    }

    #[test]
    fn refuses_escapes() {
        assert_eq!(check_relative(""), Err(PathError::Empty));
        assert_eq!(check_relative("."), Err(PathError::Empty));
        assert!(matches!(
            check_relative("../x"),
            Err(PathError::ParentDir(_))
        ));
        assert!(matches!(
            check_relative("src/../../x"),
            Err(PathError::ParentDir(_))
        ));
        assert!(matches!(
            check_relative("..\\x"),
            Err(PathError::ParentDir(_))
        ));
        assert!(matches!(
            check_relative("/etc/passwd"),
            Err(PathError::NotRelative(_))
        ));
        assert!(matches!(
            check_relative("\\Windows\\x"),
            Err(PathError::NotRelative(_))
        ));
        assert!(matches!(
            check_relative("C:/Windows/x"),
            Err(PathError::NotRelative(_))
        ));
        assert!(matches!(
            check_relative("C:x"),
            Err(PathError::NotRelative(_))
        ));
        assert!(matches!(
            check_relative("a\0b"),
            Err(PathError::NotRelative(_))
        ));
        assert!(matches!(
            check_relative(".git/config"),
            Err(PathError::GitDir(_))
        ));
        assert!(matches!(
            check_relative("sub/.GIT/hooks/x"),
            Err(PathError::GitDir(_))
        ));
    }

    #[test]
    fn resolves_only_existing_files_inside() {
        let dir = tempfile::tempdir().unwrap();
        std::fs::create_dir(dir.path().join("src")).unwrap();
        std::fs::write(dir.path().join("src/a.luau"), "x").unwrap();
        let root = ProjectRoot::new(dir.path()).unwrap();
        assert!(
            root.resolve_existing("src/a.luau")
                .unwrap()
                .starts_with(root.path())
        );
        assert!(matches!(
            root.resolve_existing("src/missing.luau"),
            Err(PathError::NotFound(_))
        ));
    }

    #[cfg(unix)]
    #[test]
    fn refuses_symlinks_that_leave_the_project() {
        let outside = tempfile::tempdir().unwrap();
        std::fs::write(outside.path().join("secret"), "s").unwrap();
        let dir = tempfile::tempdir().unwrap();
        std::os::unix::fs::symlink(outside.path().join("secret"), dir.path().join("link")).unwrap();
        let root = ProjectRoot::new(dir.path()).unwrap();
        assert!(matches!(
            root.resolve_existing("link"),
            Err(PathError::OutsideProject(_))
        ));
    }
}
