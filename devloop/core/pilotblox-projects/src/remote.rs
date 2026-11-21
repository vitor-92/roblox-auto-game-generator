//! Keeping the project in step with a repository the creator chose (GitHub,
//! GitLab or any git host over HTTPS). The remote is git's own `origin`, so
//! the creator's other tools see the same setup. Sync only moves commits:
//! saved changes go up, changes made elsewhere come down when they simply
//! continue this history; two histories that split are never merged here.

use std::cell::Cell;
use std::path::Path;

use git2::{
    AutotagOption, BranchType, Cred, ErrorClass, ErrorCode, FetchOptions, PushOptions,
    RemoteCallbacks, Repository, build::CheckoutBuilder,
};
use serde::Serialize;

use crate::error::{ProjectError, Result};

pub const REMOTE: &str = "origin";
const AUTO_SYNC_KEY: &str = "pilotblox.autosync";

/// What the code screen shows about the remote.
#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub struct RemoteStatus {
    pub url: Option<String>,
    pub branch: Option<String>,
    pub auto_sync: bool,
    /// Commits here the remote did not have at the last sync.
    pub ahead: usize,
    /// Commits on the remote not here yet, as of the last sync.
    pub behind: usize,
}

#[derive(Debug, Clone, Copy, Serialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum SyncOutcome {
    UpToDate,
    Pushed,
    Pulled,
}

#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub struct SyncReport {
    pub outcome: SyncOutcome,
    /// Commits sent up or brought down.
    pub commits: usize,
}

/// Checks an address before it becomes the remote: HTTPS only (the token
/// travels encrypted), and no user or password written into it.
pub fn check_url(url: &str) -> Result<String> {
    let url = url.trim();
    let Some(rest) = url.strip_prefix("https://") else {
        return Err(ProjectError::BadRemoteUrl);
    };
    let host = rest.split('/').next().unwrap_or_default();
    let path = rest.get(host.len()..).unwrap_or_default().trim_matches('/');
    let bad = host.is_empty()
        || host.contains('@')
        || path.is_empty()
        || url.chars().any(|c| c.is_whitespace() || c.is_control());
    if bad {
        return Err(ProjectError::BadRemoteUrl);
    }
    Ok(url.to_owned())
}

fn current_branch(repo: &Repository) -> Result<String> {
    let head = repo.head().map_err(|_| ProjectError::EmptyHistory)?;
    head.shorthand()
        .ok()
        .filter(|_| head.is_branch())
        .map(str::to_owned)
        .ok_or(ProjectError::EmptyHistory)
}

pub fn status(root: &Path) -> Result<RemoteStatus> {
    let repo = Repository::open(root)?;
    let url = repo
        .find_remote(REMOTE)
        .ok()
        .and_then(|r| r.url().ok().map(str::to_owned));
    let branch = current_branch(&repo).ok();
    let auto_sync = repo.config()?.get_bool(AUTO_SYNC_KEY).unwrap_or(false);
    let (mut ahead, mut behind) = (0, 0);
    if let Some(branch) = &branch {
        let local = repo.refname_to_id(&format!("refs/heads/{branch}")).ok();
        let tracked = repo
            .find_branch(&format!("{REMOTE}/{branch}"), BranchType::Remote)
            .ok()
            .and_then(|b| b.get().target());
        match (local, tracked) {
            (Some(local), Some(tracked)) => {
                (ahead, behind) = repo.graph_ahead_behind(local, tracked)?;
            }
            (Some(local), None) if url.is_some() => {
                // Never synced: everything here is still to go up.
                let mut walk = repo.revwalk()?;
                walk.push(local)?;
                ahead = walk.count();
            }
            _ => {}
        }
    }
    Ok(RemoteStatus {
        url,
        branch,
        auto_sync,
        ahead,
        behind,
    })
}

/// Sets (or, with `None`, removes) the remote and whether saves sync on their own.
pub fn configure(root: &Path, url: Option<&str>, auto_sync: bool) -> Result<RemoteStatus> {
    let repo = Repository::open(root)?;
    match url {
        Some(url) => {
            let url = check_url(url)?;
            if repo.find_remote(REMOTE).is_ok() {
                repo.remote_set_url(REMOTE, &url)?;
            } else {
                repo.remote(REMOTE, &url)?;
            }
        }
        None => {
            if repo.find_remote(REMOTE).is_ok() {
                repo.remote_delete(REMOTE)?;
            }
        }
    }
    repo.config()?
        .set_bool(AUTO_SYNC_KEY, auto_sync && url.is_some())?;
    status(root)
}

/// Callbacks that answer the host's login with the token, once: a refused
/// token fails instead of being offered forever.
fn callbacks<'a>(token: Option<&'a str>, tried: &'a Cell<bool>) -> RemoteCallbacks<'a> {
    let mut callbacks = RemoteCallbacks::new();
    callbacks.credentials(move |_url, _user, _allowed| match token {
        Some(token) if !tried.replace(true) => Cred::userpass_plaintext("x-access-token", token),
        _ => Err(git2::Error::from_str("authentication failed")),
    });
    callbacks
}

fn network_error(error: git2::Error, tried: &Cell<bool>) -> ProjectError {
    let auth = error.code() == ErrorCode::Auth
        || tried.get()
        || (error.class() == ErrorClass::Http && error.message().contains("401"));
    if auth {
        ProjectError::RemoteAuth
    } else if matches!(
        error.class(),
        ErrorClass::Net | ErrorClass::Http | ErrorClass::Ssl
    ) {
        ProjectError::RemoteUnreachable(error.message().to_owned())
    } else {
        ProjectError::Git(error)
    }
}

/// Fetches, then pushes or fast-forwards. `token` is the creator's access
/// token from the system vault (`None` for hosts that need none).
pub fn sync(root: &Path, token: Option<&str>) -> Result<SyncReport> {
    let repo = Repository::open(root)?;
    let mut remote = repo
        .find_remote(REMOTE)
        .map_err(|_| ProjectError::NoRemote)?;
    let branch = current_branch(&repo)?;
    let local_ref = format!("refs/heads/{branch}");
    let tracking_ref = format!("refs/remotes/{REMOTE}/{branch}");

    let tried = Cell::new(false);
    let mut fetch = FetchOptions::new();
    fetch
        .remote_callbacks(callbacks(token, &tried))
        .download_tags(AutotagOption::None);
    remote
        .fetch(
            &[format!("+{local_ref}:{tracking_ref}")],
            Some(&mut fetch),
            None,
        )
        .map_err(|e| network_error(e, &tried))?;

    let local = repo.refname_to_id(&local_ref)?;
    let theirs = repo.refname_to_id(&tracking_ref).ok();
    match theirs {
        Some(theirs) if theirs == local => Ok(SyncReport {
            outcome: SyncOutcome::UpToDate,
            commits: 0,
        }),
        Some(theirs) if repo.graph_descendant_of(theirs, local)? => {
            // Changes made elsewhere continue this history: bring them down.
            // A safe checkout stops if a file with unsaved changes is touched.
            let (_, behind) = repo.graph_ahead_behind(local, theirs)?;
            let target = repo.find_object(theirs, None)?;
            repo.checkout_tree(&target, Some(CheckoutBuilder::new().safe()))
                .map_err(|_| ProjectError::DirtyWorkingTree)?;
            repo.reference(&local_ref, theirs, true, "pilotblox: sync from remote")?;
            Ok(SyncReport {
                outcome: SyncOutcome::Pulled,
                commits: behind,
            })
        }
        Some(theirs) if !repo.graph_descendant_of(local, theirs)? => Err(ProjectError::Diverged),
        _ => {
            let commits = match theirs {
                Some(theirs) => repo.graph_ahead_behind(local, theirs)?.0,
                None => {
                    let mut walk = repo.revwalk()?;
                    walk.push(local)?;
                    walk.count()
                }
            };
            let rejected: std::cell::RefCell<Option<String>> = std::cell::RefCell::new(None);
            let tried = Cell::new(false);
            let mut push_callbacks = callbacks(token, &tried);
            push_callbacks.push_update_reference(|_, status| {
                if let Some(status) = status {
                    *rejected.borrow_mut() = Some(status.to_owned());
                }
                Ok(())
            });
            let mut push = PushOptions::new();
            push.remote_callbacks(push_callbacks);
            remote
                .push(&[format!("{local_ref}:{local_ref}")], Some(&mut push))
                .map_err(|e| network_error(e, &tried))?;
            drop(push);
            if let Some(reason) = rejected.into_inner() {
                return Err(ProjectError::RemoteRejected(reason));
            }
            repo.reference(&tracking_ref, local, true, "pilotblox: pushed")?;
            Ok(SyncReport {
                outcome: SyncOutcome::Pushed,
                commits,
            })
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::repo::Repo;
    use std::fs;

    fn project(dir: &Path) -> Repo {
        let repo = Repo::init(dir).unwrap();
        fs::write(dir.join("a.luau"), "local a = 1\n").unwrap();
        repo.commit_all("first").unwrap();
        repo
    }

    /// A local bare repository stands in for the host: same protocol, no network.
    fn point_at(root: &Path, bare: &Path) {
        let repo = Repository::open(root).unwrap();
        repo.remote(REMOTE, &bare.to_string_lossy()).unwrap();
    }

    #[test]
    fn urls_must_be_https_without_credentials() {
        assert_eq!(
            check_url(" https://github.com/ana/game.git ").unwrap(),
            "https://github.com/ana/game.git"
        );
        for bad in [
            "http://github.com/ana/game",
            "git@github.com:ana/game.git",
            "https://ana:secret@github.com/ana/game",
            "https://github.com",
            "https://github.com/ana/ga me",
            "file:///c/repo",
        ] {
            assert!(check_url(bad).is_err(), "{bad}");
        }
    }

    #[test]
    fn configure_sets_and_removes_origin() {
        let dir = tempfile::TempDir::new().unwrap();
        project(dir.path());
        let set = configure(dir.path(), Some("https://github.com/ana/game.git"), true).unwrap();
        assert_eq!(set.url.as_deref(), Some("https://github.com/ana/game.git"));
        assert!(set.auto_sync);
        assert_eq!(set.branch.as_deref(), Some("main"));
        assert_eq!(set.ahead, 1);
        let gone = configure(dir.path(), None, true).unwrap();
        assert_eq!(gone.url, None);
        assert!(!gone.auto_sync);
        assert!(matches!(
            sync(dir.path(), None),
            Err(ProjectError::NoRemote)
        ));
    }

    #[test]
    fn pushes_pulls_and_refuses_split_histories() {
        let bare_dir = tempfile::TempDir::new().unwrap();
        // Like a new GitHub repository: empty, with `main` as its default branch.
        Repository::init_bare(bare_dir.path())
            .unwrap()
            .set_head("refs/heads/main")
            .unwrap();
        let one = tempfile::TempDir::new().unwrap();
        let repo = project(one.path());
        point_at(one.path(), bare_dir.path());

        let first = sync(one.path(), None).unwrap();
        assert_eq!((first.outcome, first.commits), (SyncOutcome::Pushed, 1));
        assert_eq!(
            sync(one.path(), None).unwrap().outcome,
            SyncOutcome::UpToDate
        );
        assert_eq!(status(one.path()).unwrap().ahead, 0);

        // A second computer clones, changes and pushes; the first brings it down.
        let two = tempfile::TempDir::new().unwrap();
        Repository::clone(&bare_dir.path().to_string_lossy(), two.path()).unwrap();
        let other = Repo::open(two.path()).unwrap().unwrap();
        fs::write(two.path().join("b.luau"), "local b = 2\n").unwrap();
        other.commit_all("from elsewhere").unwrap();
        assert_eq!(sync(two.path(), None).unwrap().outcome, SyncOutcome::Pushed);
        let pulled = sync(one.path(), None).unwrap();
        assert_eq!((pulled.outcome, pulled.commits), (SyncOutcome::Pulled, 1));
        assert_eq!(
            fs::read_to_string(one.path().join("b.luau")).unwrap(),
            "local b = 2\n"
        );
        assert!(repo.working_changes().unwrap().is_empty());

        // Both change: the histories split and nothing is touched.
        fs::write(one.path().join("a.luau"), "local a = 3\n").unwrap();
        repo.commit_all("here").unwrap();
        fs::write(two.path().join("c.luau"), "local c = 4\n").unwrap();
        other.commit_all("there").unwrap();
        sync(two.path(), None).unwrap();
        assert!(matches!(
            sync(one.path(), None),
            Err(ProjectError::Diverged)
        ));
        assert_eq!(
            fs::read_to_string(one.path().join("a.luau")).unwrap(),
            "local a = 3\n"
        );
    }
}
