//! The project's files as the code screen shows them: every file the game
//! keeps (ignored ones left out), and one file's text with a fingerprint so a
//! save never overwrites a change made meanwhile (by the agent, say).

use std::fs;
use std::path::Path;

use git2::{ObjectType, Oid, Repository};
use serde::Serialize;

use crate::error::Result;

/// Files listed at most; a game project has a few hundred.
pub const MAX_FILES: usize = 5000;
/// Files larger than this are not opened as text.
pub const MAX_TEXT_BYTES: u64 = 1024 * 1024;

/// Folders never listed, even when nothing ignores them.
const SKIPPED_DIRS: [&str; 4] = [".git", "node_modules", "target", "build"];

#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct FileEntry {
    /// Relative to the project, with `/`.
    pub path: String,
    pub size: u64,
}

#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct FileList {
    pub files: Vec<FileEntry>,
    pub truncated: bool,
}

/// One file's content for the editor.
#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct FileText {
    pub path: String,
    /// `None` for binary files and files over [`MAX_TEXT_BYTES`].
    pub text: Option<String>,
    pub size: u64,
    pub binary: bool,
    pub too_large: bool,
    /// Git blob id of the bytes on disk: what a save must still find there.
    pub hash: String,
}

/// Every file in the project, sorted, minus `.git`, build output and what
/// `.gitignore` leaves out.
pub fn list_files(root: &Path) -> Result<FileList> {
    let repo = Repository::open(root).ok();
    let mut files = Vec::new();
    let mut truncated = false;
    let mut pending = vec![root.to_path_buf()];
    'walk: while let Some(dir) = pending.pop() {
        let Ok(read) = fs::read_dir(&dir) else {
            continue;
        };
        for entry in read.flatten() {
            let Ok(kind) = entry.file_type() else {
                continue;
            };
            // Links are not followed: they could lead out of the project.
            if kind.is_symlink() {
                continue;
            }
            let full = entry.path();
            let Ok(inside) = full.strip_prefix(root) else {
                continue;
            };
            let relative = inside.to_string_lossy().replace('\\', "/");
            if kind.is_dir() {
                let name = entry.file_name().to_string_lossy().into_owned();
                if SKIPPED_DIRS.iter().any(|s| s.eq_ignore_ascii_case(&name)) {
                    continue;
                }
                if repo.as_ref().is_some_and(|r| {
                    r.is_path_ignored(Path::new(&format!("{relative}/")))
                        .unwrap_or(false)
                }) {
                    continue;
                }
                pending.push(full);
                continue;
            }
            if repo
                .as_ref()
                .is_some_and(|r| r.is_path_ignored(inside).unwrap_or(false))
            {
                continue;
            }
            if files.len() == MAX_FILES {
                truncated = true;
                break 'walk;
            }
            let size = entry.metadata().map(|m| m.len()).unwrap_or(0);
            files.push(FileEntry {
                path: relative,
                size,
            });
        }
    }
    files.sort_by_key(|f| f.path.to_lowercase());
    Ok(FileList { files, truncated })
}

/// The git blob id of some bytes, as text.
pub fn fingerprint(bytes: &[u8]) -> Result<String> {
    Ok(Oid::hash_object(ObjectType::Blob, bytes)?.to_string())
}

/// Text when the bytes are UTF-8 without NUL; `None` otherwise.
pub fn as_text(bytes: &[u8]) -> Option<String> {
    if bytes.contains(&0) {
        return None;
    }
    String::from_utf8(bytes.to_vec()).ok()
}

/// One file read for the editor. `real` is a path already checked to be
/// inside the project; `shown` is how the screen names it.
pub fn read_file(real: &Path, shown: &str) -> Result<FileText> {
    let size = fs::metadata(real)?.len();
    if size > MAX_TEXT_BYTES {
        return Ok(FileText {
            path: shown.to_owned(),
            text: None,
            size,
            binary: false,
            too_large: true,
            hash: String::new(),
        });
    }
    let bytes = fs::read(real)?;
    let text = as_text(&bytes);
    Ok(FileText {
        path: shown.to_owned(),
        binary: text.is_none(),
        text,
        size,
        too_large: false,
        hash: fingerprint(&bytes)?,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lists_kept_files_only() {
        let dir = tempfile::TempDir::new().unwrap();
        let root = dir.path();
        crate::repo::Repo::init(root).unwrap();
        fs::create_dir_all(root.join("src/server")).unwrap();
        fs::create_dir_all(root.join("build")).unwrap();
        fs::create_dir_all(root.join("secret")).unwrap();
        fs::write(root.join("src/server/Main.server.luau"), "print(1)").unwrap();
        fs::write(root.join("default.project.json"), "{}").unwrap();
        fs::write(root.join("build/game.rbxl"), "x").unwrap();
        fs::write(root.join("secret/a.txt"), "x").unwrap();
        fs::write(root.join(".gitignore"), "secret/\n*.log\n").unwrap();
        fs::write(root.join("debug.log"), "x").unwrap();
        let list = list_files(root).unwrap();
        let paths: Vec<_> = list.files.iter().map(|f| f.path.as_str()).collect();
        assert_eq!(
            paths,
            [
                ".gitignore",
                "default.project.json",
                "src/server/Main.server.luau"
            ]
        );
        assert!(!list.truncated);
    }

    #[test]
    fn reads_text_binary_and_fingerprints() {
        let dir = tempfile::TempDir::new().unwrap();
        let text = dir.path().join("a.luau");
        fs::write(&text, "local x = 1\n").unwrap();
        let read = read_file(&text, "a.luau").unwrap();
        assert_eq!(read.text.as_deref(), Some("local x = 1\n"));
        assert!(!read.binary);
        // Same id git gives the blob.
        assert_eq!(read.hash, fingerprint(b"local x = 1\n").unwrap());
        let binary = dir.path().join("i.png");
        fs::write(&binary, [0x89, b'P', 0, 1]).unwrap();
        let read = read_file(&binary, "i.png").unwrap();
        assert!(read.binary && read.text.is_none());
    }
}
