// Test-only file: helpers outside #[test] functions may unwrap too.
#![allow(clippy::unwrap_used)]

use std::fs;
use std::path::Path;

use pilotblox_projects::{
    ChangeKind, ProjectError, Registry, RegistryEntry, Repo, create_project, open_project,
};
use tempfile::TempDir;

fn repo(path: &Path) -> Repo {
    Repo::open(path)
        .unwrap()
        .expect("project has its own repository")
}

fn kinds(repo: &Repo) -> Vec<(String, ChangeKind)> {
    let mut out: Vec<_> = repo
        .working_changes()
        .unwrap()
        .into_iter()
        .map(|c| (c.path, c.kind))
        .collect();
    out.sort_by(|a, b| a.0.cmp(&b.0));
    out
}

#[test]
fn create_makes_a_committed_rojo_project() {
    let parent = TempDir::new().unwrap();
    let info = create_project(parent.path(), "Fish Quest").unwrap();

    assert_eq!(info.name, "Fish Quest");
    assert_eq!(info.path, parent.path().join("fish-quest"));
    assert_eq!(info.uncommitted, 0);
    assert_eq!(info.last_commit.as_ref().unwrap().summary, "Create project");
    for file in [
        "default.project.json",
        "src/server/init.server.luau",
        "src/client/init.client.luau",
        ".gitignore",
    ] {
        assert!(info.path.join(file).is_file(), "{file}");
    }
    assert_eq!(repo(&info.path).history(10).unwrap().len(), 1);

    assert!(matches!(
        create_project(parent.path(), "fish quest"),
        Err(ProjectError::AlreadyExists(_))
    ));
    assert!(matches!(
        create_project(parent.path(), "???"),
        Err(ProjectError::InvalidName)
    ));
    assert!(matches!(
        create_project(&parent.path().join("missing"), "x"),
        Err(ProjectError::NotFound(_))
    ));
}

#[test]
fn commit_all_tracks_new_changed_deleted_and_ignores_builds() {
    let parent = TempDir::new().unwrap();
    let root = create_project(parent.path(), "game").unwrap().path;
    let repo = repo(&root);

    fs::write(
        root.join("src/shared/Config.luau"),
        "return { speed = 2 }\n",
    )
    .unwrap();
    fs::write(root.join("src/shared/New.luau"), "return 1\n").unwrap();
    fs::remove_file(root.join("src/client/init.client.luau")).unwrap();
    fs::create_dir_all(root.join("build")).unwrap();
    fs::write(root.join("build/game.rbxl"), [0u8, 1, 2]).unwrap();
    fs::write(root.join("place.rbxl"), [0u8]).unwrap();

    assert_eq!(
        kinds(&repo),
        vec![
            (
                "src/client/init.client.luau".to_owned(),
                ChangeKind::Deleted
            ),
            ("src/shared/Config.luau".to_owned(), ChangeKind::Modified),
            ("src/shared/New.luau".to_owned(), ChangeKind::Added),
        ]
    );

    let commit = repo.commit_all("Cycle 1: speed").unwrap().unwrap();
    assert_eq!(commit.summary, "Cycle 1: speed");
    assert_eq!(commit.parents, 1);
    assert!(repo.working_changes().unwrap().is_empty());
    assert!(
        repo.commit_all("nothing").unwrap().is_none(),
        "no empty commits"
    );

    let history = repo.history(10).unwrap();
    assert_eq!(
        history
            .iter()
            .map(|c| c.summary.as_str())
            .collect::<Vec<_>>(),
        ["Cycle 1: speed", "Create project"]
    );
    assert_eq!(repo.history(1).unwrap().len(), 1);

    let diff = repo.diff_commit(&commit.short_id).unwrap();
    let paths: Vec<_> = diff
        .files
        .iter()
        .map(|f| (f.path.as_str(), f.kind))
        .collect();
    assert!(paths.contains(&("src/shared/New.luau", ChangeKind::Added)));
    assert!(paths.contains(&("src/client/init.client.luau", ChangeKind::Deleted)));
    assert!(
        !diff.files.iter().any(|f| f.path.ends_with(".rbxl")),
        "ignored files never committed"
    );
    let config = diff
        .files
        .iter()
        .find(|f| f.path == "src/shared/Config.luau")
        .unwrap();
    assert_eq!(
        (config.kind, config.binary, config.truncated),
        (ChangeKind::Modified, false, false)
    );
    assert!(config.additions >= 1 && config.deletions >= 1);
    assert!(
        config.patch.contains("+return { speed = 2 }"),
        "{}",
        config.patch
    );
}

#[test]
fn diff_detects_renames_and_rejects_bad_ids() {
    let parent = TempDir::new().unwrap();
    let root = create_project(parent.path(), "game").unwrap().path;
    let repo = repo(&root);
    fs::rename(
        root.join("src/shared/Config.luau"),
        root.join("src/shared/Settings.luau"),
    )
    .unwrap();
    let commit = repo.commit_all("Rename config").unwrap().unwrap();

    let diff = repo.diff_commit(&commit.id).unwrap();
    assert_eq!(diff.files.len(), 1);
    assert_eq!(diff.files[0].kind, ChangeKind::Renamed);
    assert_eq!(diff.files[0].path, "src/shared/Settings.luau");
    assert_eq!(
        diff.files[0].old_path.as_deref(),
        Some("src/shared/Config.luau")
    );

    for bad in ["HEAD", "zzzz", "abc", "0000000000"] {
        assert!(
            matches!(repo.diff_commit(bad), Err(ProjectError::CommitNotFound(_))),
            "{bad}"
        );
    }
}

#[test]
fn revert_undoes_one_cycle() {
    let parent = TempDir::new().unwrap();
    let root = create_project(parent.path(), "game").unwrap().path;
    let repo = repo(&root);
    let config = root.join("src/shared/Config.luau");
    let original = fs::read_to_string(&config).unwrap();

    fs::write(&config, "return { speed = 9 }\n").unwrap();
    fs::write(root.join("src/shared/Extra.luau"), "return 2\n").unwrap();
    let cycle = repo.commit_all("Cycle 1").unwrap().unwrap();
    fs::write(
        root.join("src/server/init.server.luau"),
        "print(\"cycle 2\")\n",
    )
    .unwrap();
    repo.commit_all("Cycle 2").unwrap().unwrap();

    let revert = repo.revert(&cycle.id).unwrap();
    assert_eq!(revert.summary, "Revert \"Cycle 1\"");
    assert!(revert.message.contains(&cycle.id));
    assert_eq!(fs::read_to_string(&config).unwrap(), original);
    assert!(!root.join("src/shared/Extra.luau").exists());
    assert_eq!(
        fs::read_to_string(root.join("src/server/init.server.luau")).unwrap(),
        "print(\"cycle 2\")\n",
        "later cycle kept"
    );
    assert!(repo.working_changes().unwrap().is_empty());
    assert_eq!(repo.history(10).unwrap().len(), 4);

    let first = repo.history(10).unwrap().pop().unwrap();
    assert!(matches!(
        repo.revert(&first.id),
        Err(ProjectError::FirstCommit)
    ));
}

#[test]
fn revert_refuses_dirty_tree_and_rolls_back_conflicts() {
    let parent = TempDir::new().unwrap();
    let root = create_project(parent.path(), "game").unwrap().path;
    let repo = repo(&root);
    let config = root.join("src/shared/Config.luau");

    fs::write(&config, "return { speed = 2 }\n").unwrap();
    let cycle1 = repo.commit_all("Cycle 1").unwrap().unwrap();
    fs::write(&config, "return { speed = 3 }\n").unwrap();
    let cycle2 = repo.commit_all("Cycle 2").unwrap().unwrap();

    fs::write(root.join("notes.txt"), "draft").unwrap();
    assert!(matches!(
        repo.revert(&cycle1.id),
        Err(ProjectError::DirtyWorkingTree)
    ));
    fs::remove_file(root.join("notes.txt")).unwrap();

    match repo.revert(&cycle1.id) {
        Err(ProjectError::RevertConflict(paths)) => assert_eq!(paths, ["src/shared/Config.luau"]),
        other => panic!("expected a conflict, got {other:?}"),
    }
    // Nothing changed: same file, same history, clean folder.
    assert_eq!(
        fs::read_to_string(&config).unwrap(),
        "return { speed = 3 }\n"
    );
    assert_eq!(repo.history(1).unwrap()[0].id, cycle2.id);
    assert!(repo.working_changes().unwrap().is_empty());
    // And the repository is usable afterwards.
    assert!(repo.revert(&cycle2.id).is_ok());
    assert_eq!(
        fs::read_to_string(&config).unwrap(),
        "return { speed = 2 }\n"
    );
}

#[test]
fn open_adopts_untracked_projects_and_refuses_others() {
    let dir = TempDir::new().unwrap();

    // A Rojo project without git: gets a repository and a first commit.
    let plain = dir.path().join("plain");
    fs::create_dir_all(plain.join("src")).unwrap();
    fs::write(
        plain.join("default.project.json"),
        r#"{ "name": "Plain Game", "tree": { "$className": "DataModel" } }"#,
    )
    .unwrap();
    fs::write(plain.join("src/Main.luau"), "print(1)\n").unwrap();
    let info = open_project(&plain).unwrap();
    assert_eq!(info.name, "Plain Game");
    assert_eq!(
        info.last_commit.unwrap().summary,
        "Start tracking with PilotBlox"
    );
    assert_eq!(info.uncommitted, 0);

    // Opening again reuses the repository: no new commit.
    let again = open_project(&plain).unwrap();
    assert_eq!(repo(&again.path).history(10).unwrap().len(), 1);

    // No project file.
    let empty = dir.path().join("empty");
    fs::create_dir(&empty).unwrap();
    assert!(matches!(
        open_project(&empty),
        Err(ProjectError::NotAProject(_))
    ));
    assert!(matches!(
        open_project(&dir.path().join("nope")),
        Err(ProjectError::NotFound(_))
    ));

    // Inside someone else's repository: refused, and nothing is created.
    let outer = dir.path().join("outer");
    let inner = outer.join("games/inner");
    fs::create_dir_all(&inner).unwrap();
    Repo::init(&outer).unwrap();
    fs::write(inner.join("default.project.json"), "{}").unwrap();
    assert!(matches!(
        open_project(&inner),
        Err(ProjectError::InsideOtherRepository { .. })
    ));
    assert!(!inner.join(".git").exists());
    assert!(matches!(
        create_project(&outer, "new"),
        Err(ProjectError::InsideOtherRepository { .. })
    ));
    assert!(!outer.join("new").exists());
}

#[test]
fn registry_round_trip() {
    let dir = TempDir::new().unwrap();
    let file = dir.path().join("data/projects.json");
    let mut registry = Registry::load(&file).unwrap();
    assert!(registry.entries().is_empty());

    let entry = |name: &str, path: &str| RegistryEntry {
        name: name.into(),
        path: path.into(),
        added_at: 1,
    };
    registry.add(entry("A", "/games/a"));
    registry.add(entry("B", "/games/b"));
    registry.add(entry("A renamed", "/games/a"));
    registry.save(&file).unwrap();

    let mut loaded = Registry::load(&file).unwrap();
    assert_eq!(loaded, registry);
    assert_eq!(
        loaded
            .entries()
            .iter()
            .map(|e| e.name.as_str())
            .collect::<Vec<_>>(),
        ["A renamed", "B"]
    );
    assert!(loaded.remove(Path::new("/games/a")));
    assert!(!loaded.remove(Path::new("/games/a")));
    assert_eq!(loaded.entries().len(), 1);

    fs::write(&file, "not json").unwrap();
    assert!(matches!(
        Registry::load(&file),
        Err(ProjectError::BadRegistry(_))
    ));
    fs::write(&file, r#"{ "version": 99, "projects": [] }"#).unwrap();
    assert!(matches!(
        Registry::load(&file),
        Err(ProjectError::BadRegistry(_))
    ));
}
