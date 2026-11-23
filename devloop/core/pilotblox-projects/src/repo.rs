//! The project's local git repository: commit everything, history, the
//! changes of one commit, uncommitted changes and reverting a commit.

use std::path::{Path, PathBuf};

use git2::{
    Commit, Delta, DiffFindOptions, DiffOptions, ErrorCode, IndexAddOption, Oid, Patch, Repository,
    RepositoryInitOptions, ResetType, RevertOptions, Signature, Sort, Status, StatusOptions,
};
use serde::Serialize;

use crate::error::{ProjectError, Result};

/// Patches longer than this are cut (per file) before going to the screen.
pub const MAX_PATCH_BYTES: usize = 64 * 1024;

#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct CommitSummary {
    pub id: String,
    pub short_id: String,
    /// First line of the message.
    pub summary: String,
    pub message: String,
    pub author: String,
    /// Seconds since the Unix epoch.
    pub time: i64,
    pub parents: usize,
}

#[derive(Debug, Clone, Copy, Serialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum ChangeKind {
    Added,
    Modified,
    Deleted,
    Renamed,
}

/// A file changed since the last commit.
#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct WorkingChange {
    pub path: String,
    pub kind: ChangeKind,
}

/// One file in a commit.
#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct FileChange {
    pub path: String,
    /// Previous path, for renames.
    pub old_path: Option<String>,
    pub kind: ChangeKind,
    pub additions: usize,
    pub deletions: usize,
    pub binary: bool,
    /// Unified diff text, cut at [`MAX_PATCH_BYTES`].
    pub patch: String,
    pub truncated: bool,
}

#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct CommitDiff {
    pub commit: CommitSummary,
    pub files: Vec<FileChange>,
}

pub struct Repo {
    inner: Repository,
}

impl Repo {
    /// Starts a repository in `root` with `main` as the first branch.
    pub fn init(root: &Path) -> Result<Self> {
        let mut options = RepositoryInitOptions::new();
        options.initial_head("main").no_reinit(true);
        let inner = Repository::init_opts(root, &options)?;
        // Files must come back byte for byte, whatever the creator's global
        // git settings say (core.autocrlf=true would turn LF into CRLF).
        let mut config = inner.config()?;
        config.set_bool("core.autocrlf", false)?;
        config.set_str("core.eol", "lf")?;
        Ok(Self { inner })
    }

    /// Opens the repository whose working folder is exactly `root`.
    /// `None` when `root` has no repository of its own.
    pub fn open(root: &Path) -> Result<Option<Self>> {
        let inner = match Repository::open(root) {
            Ok(inner) => inner,
            Err(error) if error.code() == ErrorCode::NotFound => return Ok(None),
            Err(error) => return Err(error.into()),
        };
        let same = match (inner.workdir(), root.canonicalize()) {
            (Some(workdir), Ok(root)) => {
                workdir.canonicalize().ok().as_deref() == Some(root.as_path())
            }
            _ => false,
        };
        Ok(same.then_some(Self { inner }))
    }

    /// The working folder of a repository that contains `path`, if any.
    pub fn enclosing_repository(path: &Path) -> Option<PathBuf> {
        let repo = Repository::discover(path).ok()?;
        repo.workdir().map(Path::to_path_buf)
    }

    fn signature(&self) -> Result<Signature<'static>> {
        // The creator's own git identity if they have one; ours otherwise.
        match self.inner.signature() {
            Ok(signature) => Ok(signature.to_owned()),
            Err(_) => Ok(Signature::now("PilotBlox", "pilotblox@localhost")?),
        }
    }

    fn head_commit(&self) -> Result<Option<Commit<'_>>> {
        match self.inner.head() {
            Ok(head) => Ok(Some(head.peel_to_commit()?)),
            Err(error) if matches!(error.code(), ErrorCode::UnbornBranch | ErrorCode::NotFound) => {
                Ok(None)
            }
            Err(error) => Err(error.into()),
        }
    }

    /// Stages every change (new, changed and deleted files, minus ignored
    /// ones) and commits it. `None` when nothing changed.
    pub fn commit_all(&self, message: &str) -> Result<Option<CommitSummary>> {
        let mut index = self.inner.index()?;
        index.add_all(["*"], IndexAddOption::DEFAULT, None)?;
        index.update_all(["*"], None)?;
        index.write()?;
        let tree_id = index.write_tree()?;
        let parent = self.head_commit()?;
        if parent.as_ref().is_some_and(|p| p.tree_id() == tree_id) {
            return Ok(None);
        }
        let tree = self.inner.find_tree(tree_id)?;
        let signature = self.signature()?;
        let parents: Vec<&Commit<'_>> = parent.iter().collect();
        let id = self.inner.commit(
            Some("HEAD"),
            &signature,
            &signature,
            message,
            &tree,
            &parents,
        )?;
        Ok(Some(summarize(&self.inner.find_commit(id)?)))
    }

    /// Commits only these files (relative to the root), leaving every other
    /// change as it was. `None` when they did not change.
    pub fn commit_paths(&self, paths: &[&str], message: &str) -> Result<Option<CommitSummary>> {
        let mut index = self.inner.index()?;
        for path in paths {
            let workdir = self
                .inner
                .workdir()
                .map(Path::to_path_buf)
                .unwrap_or_default();
            if workdir.join(path).exists() {
                index.add_path(Path::new(path))?;
            } else {
                let _ = index.remove_path(Path::new(path));
            }
        }
        index.write()?;
        let tree_id = index.write_tree()?;
        let parent = self.head_commit()?;
        if parent.as_ref().is_some_and(|p| p.tree_id() == tree_id) {
            return Ok(None);
        }
        let tree = self.inner.find_tree(tree_id)?;
        let signature = self.signature()?;
        let parents: Vec<&Commit<'_>> = parent.iter().collect();
        let id = self.inner.commit(
            Some("HEAD"),
            &signature,
            &signature,
            message,
            &tree,
            &parents,
        )?;
        Ok(Some(summarize(&self.inner.find_commit(id)?)))
    }

    /// Newest first, at most `limit` commits.
    pub fn history(&self, limit: usize) -> Result<Vec<CommitSummary>> {
        if self.head_commit()?.is_none() {
            return Ok(Vec::new());
        }
        let mut walk = self.inner.revwalk()?;
        walk.set_sorting(Sort::TOPOLOGICAL | Sort::TIME)?;
        walk.push_head()?;
        let mut out = Vec::new();
        for id in walk.take(limit) {
            out.push(summarize(&self.inner.find_commit(id?)?));
        }
        Ok(out)
    }

    /// Files changed since the last commit, ignored files excluded.
    pub fn working_changes(&self) -> Result<Vec<WorkingChange>> {
        let mut options = StatusOptions::new();
        options
            .include_untracked(true)
            .recurse_untracked_dirs(true)
            .include_ignored(false)
            .renames_head_to_index(true);
        let statuses = self.inner.statuses(Some(&mut options))?;
        let mut out = Vec::new();
        for entry in statuses.iter() {
            let Ok(path) = entry.path() else { continue };
            let Some(kind) = status_kind(entry.status()) else {
                continue;
            };
            out.push(WorkingChange {
                path: path.to_owned(),
                kind,
            });
        }
        Ok(out)
    }

    fn find_commit(&self, id: &str) -> Result<Commit<'_>> {
        let not_found = || ProjectError::CommitNotFound(id.to_owned());
        if id.len() < 4 || !id.chars().all(|c| c.is_ascii_hexdigit()) {
            return Err(not_found());
        }
        self.inner
            .find_commit_by_prefix(id)
            .map_err(|_| not_found())
    }

    /// What one commit changed, against its first parent.
    pub fn diff_commit(&self, id: &str) -> Result<CommitDiff> {
        let commit = self.find_commit(id)?;
        let new_tree = commit.tree()?;
        let old_tree = match commit.parent_count() {
            0 => None,
            _ => Some(commit.parent(0)?.tree()?),
        };
        let mut options = DiffOptions::new();
        options.context_lines(3);
        let mut diff =
            self.inner
                .diff_tree_to_tree(old_tree.as_ref(), Some(&new_tree), Some(&mut options))?;
        diff.find_similar(Some(DiffFindOptions::new().renames(true)))?;

        let files = files_of(&diff)?;
        Ok(CommitDiff {
            commit: summarize(&commit),
            files,
        })
    }

    /// What changed since the last commit, file by file, new files included.
    pub fn working_diff(&self) -> Result<Vec<FileChange>> {
        let head = self.head_commit()?;
        let tree = match &head {
            Some(commit) => Some(commit.tree()?),
            None => None,
        };
        let mut options = DiffOptions::new();
        options
            .context_lines(3)
            .include_untracked(true)
            .recurse_untracked_dirs(true)
            .show_untracked_content(true);
        let mut diff = self
            .inner
            .diff_tree_to_workdir_with_index(tree.as_ref(), Some(&mut options))?;
        diff.find_similar(Some(DiffFindOptions::new().renames(true)))?;
        files_of(&diff)
    }

    /// A file's bytes in the last commit; `None` when it was not there.
    pub fn file_at_head(&self, path: &str) -> Result<Option<Vec<u8>>> {
        let Some(commit) = self.head_commit()? else {
            return Ok(None);
        };
        let entry = match commit.tree()?.get_path(Path::new(path)) {
            Ok(entry) => entry,
            Err(error) if error.code() == ErrorCode::NotFound => return Ok(None),
            Err(error) => return Err(error.into()),
        };
        let blob = entry.to_object(&self.inner)?.peel_to_blob()?;
        Ok(Some(blob.content().to_vec()))
    }

    /// Puts one file back as it was in the last commit; a file the last
    /// commit did not have is deleted. `real` is the checked path on disk.
    pub fn discard(&self, path: &str, real: &Path) -> Result<()> {
        match self.file_at_head(path)? {
            Some(bytes) => {
                if let Some(parent) = real.parent() {
                    std::fs::create_dir_all(parent)?;
                }
                std::fs::write(real, bytes)?;
            }
            None => {
                if real.is_file() {
                    std::fs::remove_file(real)?;
                }
            }
        }
        // Drop anything staged for it, so the file matches the commit again.
        if let Some(commit) = self.head_commit()? {
            self.inner.reset_default(Some(commit.as_object()), [path])?;
        }
        Ok(())
    }

    /// Undoes one commit with a new commit. Needs a clean working folder;
    /// on a conflict nothing changes and the conflicting files are named.
    pub fn revert(&self, id: &str) -> Result<CommitSummary> {
        if !self.working_changes()?.is_empty() {
            return Err(ProjectError::DirtyWorkingTree);
        }
        let commit = self.find_commit(id)?;
        match commit.parent_count() {
            0 => return Err(ProjectError::FirstCommit),
            1 => {}
            _ => return Err(ProjectError::MergeCommit),
        }
        let head = self.head_commit()?.ok_or(ProjectError::EmptyHistory)?;

        self.inner
            .revert(&commit, Some(&mut RevertOptions::new()))?;
        let mut index = self.inner.index()?;
        if index.has_conflicts() {
            let mut paths = Vec::new();
            for conflict in index.conflicts()? {
                let conflict = conflict?;
                let entry = conflict.our.or(conflict.their).or(conflict.ancestor);
                if let Some(entry) = entry {
                    paths.push(String::from_utf8_lossy(&entry.path).into_owned());
                }
            }
            paths.sort();
            paths.dedup();
            self.inner.reset(head.as_object(), ResetType::Hard, None)?;
            self.inner.cleanup_state()?;
            return Err(ProjectError::RevertConflict(paths));
        }

        let tree = self.inner.find_tree(index.write_tree()?)?;
        let signature = self.signature()?;
        let message = format!(
            "Revert \"{}\"\n\nThis reverts commit {}.",
            commit.summary().ok().flatten().unwrap_or_default(),
            commit.id()
        );
        let id = self.inner.commit(
            Some("HEAD"),
            &signature,
            &signature,
            &message,
            &tree,
            &[&head],
        )?;
        self.inner.cleanup_state()?;
        Ok(summarize(&self.inner.find_commit(id)?))
    }
}

/// One entry per file of a diff, with its patch cut at [`MAX_PATCH_BYTES`].
fn files_of(diff: &git2::Diff<'_>) -> Result<Vec<FileChange>> {
    let mut files = Vec::new();
    for index in 0..diff.deltas().len() {
        let Some(delta) = diff.get_delta(index) else {
            continue;
        };
        let kind = match delta.status() {
            Delta::Added | Delta::Copied | Delta::Untracked => ChangeKind::Added,
            Delta::Deleted => ChangeKind::Deleted,
            Delta::Renamed => ChangeKind::Renamed,
            _ => ChangeKind::Modified,
        };
        let new_path = delta
            .new_file()
            .path()
            .map(|p| p.to_string_lossy().replace('\\', "/"));
        let old_path = delta
            .old_file()
            .path()
            .map(|p| p.to_string_lossy().replace('\\', "/"));
        let path = new_path
            .clone()
            .or_else(|| old_path.clone())
            .unwrap_or_default();

        let mut change = FileChange {
            path,
            old_path: (kind == ChangeKind::Renamed).then_some(old_path).flatten(),
            kind,
            additions: 0,
            deletions: 0,
            binary: delta.flags().is_binary(),
            patch: String::new(),
            truncated: false,
        };
        if let Some(mut patch) = Patch::from_diff(diff, index)? {
            change.binary |= patch.delta().flags().is_binary();
            let (_, additions, deletions) = patch.line_stats()?;
            change.additions = additions;
            change.deletions = deletions;
            if !change.binary {
                let buf = patch.to_buf()?;
                let (text, truncated) = cut(&String::from_utf8_lossy(&buf), MAX_PATCH_BYTES);
                change.patch = text;
                change.truncated = truncated;
            }
        }
        files.push(change);
    }
    Ok(files)
}

fn summarize(commit: &Commit<'_>) -> CommitSummary {
    let id: Oid = commit.id();
    let id = id.to_string();
    CommitSummary {
        short_id: id.chars().take(7).collect(),
        id,
        summary: commit
            .summary()
            .ok()
            .flatten()
            .unwrap_or_default()
            .to_owned(),
        message: commit.message().unwrap_or_default().to_owned(),
        author: commit.author().name().unwrap_or_default().to_owned(),
        time: commit.time().seconds(),
        parents: commit.parent_count(),
    }
}

fn status_kind(status: Status) -> Option<ChangeKind> {
    if status.intersects(Status::INDEX_RENAMED | Status::WT_RENAMED) {
        Some(ChangeKind::Renamed)
    } else if status.intersects(Status::INDEX_NEW | Status::WT_NEW) {
        Some(ChangeKind::Added)
    } else if status.intersects(Status::INDEX_DELETED | Status::WT_DELETED) {
        Some(ChangeKind::Deleted)
    } else if status.intersects(
        Status::INDEX_MODIFIED
            | Status::WT_MODIFIED
            | Status::INDEX_TYPECHANGE
            | Status::WT_TYPECHANGE
            | Status::CONFLICTED,
    ) {
        Some(ChangeKind::Modified)
    } else {
        None
    }
}

/// `text` cut to at most `max` bytes on a character boundary.
fn cut(text: &str, max: usize) -> (String, bool) {
    if text.len() <= max {
        return (text.to_owned(), false);
    }
    let mut end = max;
    while !text.is_char_boundary(end) {
        end -= 1;
    }
    (text[..end].to_owned(), true)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn cut_respects_char_boundaries() {
        assert_eq!(cut("abc", 5), ("abc".to_owned(), false));
        assert_eq!(cut("ééé", 3), ("é".to_owned(), true));
        assert_eq!(cut("ab", 2), ("ab".to_owned(), false));
    }

    #[test]
    fn commit_paths_leaves_other_changes() {
        let dir = tempfile::TempDir::new().unwrap();
        let root = dir.path();
        let repo = Repo::init(root).unwrap();
        std::fs::write(
            root.join("a.luau"),
            "local a = 1
",
        )
        .unwrap();
        repo.commit_all("first").unwrap();
        std::fs::write(
            root.join("pilotblox.json"),
            "{}
",
        )
        .unwrap();
        std::fs::write(
            root.join("a.luau"),
            "local a = 2
",
        )
        .unwrap();
        assert!(
            repo.commit_paths(&["pilotblox.json"], "settings")
                .unwrap()
                .is_some()
        );
        let left: Vec<_> = repo
            .working_changes()
            .unwrap()
            .into_iter()
            .map(|c| c.path)
            .collect();
        assert_eq!(left, ["a.luau"]);
        assert!(
            repo.commit_paths(&["pilotblox.json"], "again")
                .unwrap()
                .is_none()
        );
    }

    #[test]
    fn working_diff_head_file_and_discard() {
        let dir = tempfile::TempDir::new().unwrap();
        let root = dir.path();
        let repo = Repo::init(root).unwrap();
        std::fs::write(
            root.join("a.luau"),
            "local a = 1
",
        )
        .unwrap();
        repo.commit_all("first").unwrap();
        std::fs::write(
            root.join("a.luau"),
            "local a = 2
",
        )
        .unwrap();
        std::fs::write(
            root.join("b.luau"),
            "local b = 1
",
        )
        .unwrap();
        let diff = repo.working_diff().unwrap();
        let kinds: Vec<_> = diff
            .iter()
            .map(|f| (f.path.as_str(), f.kind, f.additions, f.deletions))
            .collect();
        assert_eq!(
            kinds,
            [
                ("a.luau", ChangeKind::Modified, 1, 1),
                ("b.luau", ChangeKind::Added, 1, 0)
            ]
        );
        assert!(diff[0].patch.contains("+local a = 2"));
        assert_eq!(
            repo.file_at_head("a.luau").unwrap().as_deref(),
            Some(
                &b"local a = 1
"[..]
            )
        );
        assert_eq!(repo.file_at_head("b.luau").unwrap(), None);
        repo.discard("a.luau", &root.join("a.luau")).unwrap();
        repo.discard("b.luau", &root.join("b.luau")).unwrap();
        assert!(repo.working_changes().unwrap().is_empty());
        assert!(!root.join("b.luau").exists());
    }
}
