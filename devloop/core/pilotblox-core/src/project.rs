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
    /// `pilotblox.json` holds the Roblox ids publishing goes to; only the app
    /// changes it, never a tool the server asks for (F5.11).
    #[error("{0} is managed by the PilotBlox app and cannot be changed by the agent")]
    Protected(String),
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

/// The project's PilotBlox settings (Roblox ids): changed by the app only.
pub const PROTECTED_FILE: &str = "pilotblox.json";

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

    /// The real path is inside the project and not in `.git`. Checked after
    /// resolving, so an 8.3 short name (`GIT~1`) or a link to `.git` is caught.
    fn check_real(&self, real: &Path, path: &str) -> Result<(), PathError> {
        let Ok(inside) = real.strip_prefix(&self.root) else {
            return Err(PathError::OutsideProject(path.into()));
        };
        if inside
            .components()
            .any(|c| c.as_os_str().eq_ignore_ascii_case(".git"))
        {
            return Err(PathError::GitDir(path.into()));
        }
        Ok(())
    }

    /// Refuses files only the app may change (for write, edit and delete tools).
    pub fn check_writable(&self, real: &Path, path: &str) -> Result<(), PathError> {
        let protected = real
            .strip_prefix(&self.root)
            .map(|inside| inside.as_os_str().eq_ignore_ascii_case(PROTECTED_FILE))
            .unwrap_or(true);
        if protected {
            Err(PathError::Protected(path.into()))
        } else {
            Ok(())
        }
    }

    /// Real path of an existing file inside the project. Symbolic links that
    /// lead outside are refused because the check runs on the canonical path.
    pub fn resolve_existing(&self, path: &str) -> Result<PathBuf, PathError> {
        let relative = check_relative(path)?;
        let joined = self.root.join(relative);
        let real = joined
            .canonicalize()
            .map_err(|_| PathError::NotFound(path.into()))?;
        self.check_real(&real, path)?;
        Ok(real)
    }

    /// A folder inside the project: `""` or `"."` is the project itself.
    pub fn resolve_dir(&self, path: &str) -> Result<PathBuf, PathError> {
        let trimmed = path.trim();
        if trimmed.is_empty() || trimmed == "." || trimmed == "./" {
            return Ok(self.root.clone());
        }
        self.resolve_existing(trimmed)
    }

    /// Where a file that may not exist yet would go. The deepest existing
    /// ancestor is resolved on disk (so a link leading outside is refused);
    /// the missing folders are created inside the project. A file that
    /// already exists is checked like [`Self::resolve_existing`].
    pub fn resolve_for_write(&self, path: &str) -> Result<PathBuf, PathError> {
        let relative = check_relative(path)?;
        let joined = self.root.join(&relative);
        if joined.exists() || joined.is_symlink() {
            return self.resolve_existing(path);
        }
        let mut existing = joined.clone();
        let mut missing = Vec::new();
        while !existing.exists() {
            let Some(name) = existing.file_name() else {
                return Err(PathError::NotRelative(path.into()));
            };
            missing.push(name.to_owned());
            if !existing.pop() {
                return Err(PathError::NotRelative(path.into()));
            }
        }
        let real_parent = existing
            .canonicalize()
            .map_err(|_| PathError::NotFound(path.into()))?;
        if real_parent != self.root {
            self.check_real(&real_parent, path)?;
        }
        let mut target = real_parent;
        for name in missing.into_iter().rev() {
            target.push(name);
        }
        Ok(target)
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

    #[test]
    fn git_and_the_settings_file_stay_out_of_reach_after_resolving() {
        let dir = tempfile::TempDir::new().unwrap();
        std::fs::create_dir_all(dir.path().join(".git/hooks")).unwrap();
        std::fs::write(dir.path().join(".git/config"), "[core]").unwrap();
        std::fs::write(dir.path().join("pilotblox.json"), "{}").unwrap();
        std::fs::write(dir.path().join("game.luau"), "return 1").unwrap();
        let root = ProjectRoot::new(dir.path()).unwrap();
        // A short or differently cased name that resolves into .git is refused.
        for name in ["GIT~1/config", ".GIT/config", "Git~1/hooks"] {
            let result = root.resolve_existing(name);
            assert!(result.is_err(), "{name} resolved to {result:?}");
        }
        assert!(root.resolve_for_write("GIT~1/hooks/pre-commit").is_err());
        // pilotblox.json reads fine but is not writable by tools.
        let settings = root.resolve_existing("pilotblox.json").unwrap();
        assert!(matches!(
            root.check_writable(&settings, "pilotblox.json"),
            Err(PathError::Protected(_))
        ));
        let other = root.resolve_existing("game.luau").unwrap();
        assert!(root.check_writable(&other, "game.luau").is_ok());
        let new_file = root.resolve_for_write("PILOTBLOX.JSON").unwrap();
        assert!(root.check_writable(&new_file, "PILOTBLOX.JSON").is_err());
    }
}
