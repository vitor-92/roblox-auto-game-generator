// Test-only file: helpers outside #[test] functions may unwrap too.
#![allow(clippy::unwrap_used)]

use devloop_toolchain::{ToolchainError, build, run_luau_isolated};
use std::fs;
use std::path::{Path, PathBuf};
use std::time::Duration;

const LIMIT: Duration = Duration::from_secs(30);

const PROJECT: &str = r#"{
  "name": "fixture",
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": { "$className": "ReplicatedStorage", "Shared": { "$path": "src" } }
  }
}"#;

fn exe() -> PathBuf {
    PathBuf::from(env!("CARGO_BIN_EXE_devloop-toolchain"))
}

fn write(path: &Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
}

#[test]
fn builds_a_place_from_a_rojo_project() {
    let dir = tempfile::tempdir().unwrap();
    write(&dir.path().join("default.project.json"), PROJECT);
    write(&dir.path().join("src/Greeting.luau"), "return 'hello'\n");
    let output = dir.path().join("out/fixture.rbxl");
    fs::create_dir_all(output.parent().unwrap()).unwrap();

    build(dir.path(), &output).unwrap();

    assert!(fs::metadata(&output).unwrap().len() > 0);
}

#[test]
fn refuses_a_folder_without_a_project() {
    let dir = tempfile::tempdir().unwrap();
    let err = build(dir.path(), &dir.path().join("x.rbxl")).unwrap_err();
    assert!(matches!(err, ToolchainError::ProjectNotFound(_)));
}

#[test]
fn runs_luau_in_a_child_process_with_requires_and_exit_status() {
    let dir = tempfile::tempdir().unwrap();
    write(
        &dir.path().join("tests/lib.luau"),
        "return { double = function(x) return x * 2 end }\n",
    );
    write(
        &dir.path().join("tests/pass.luau"),
        "local lib = require('./lib')\nassert(lib.double(21) == 42)\nprint('ok from luau')\n",
    );
    write(&dir.path().join("tests/fail.luau"), "error('boom')\n");
    write(
        &dir.path().join("tests/code.luau"),
        "local process = require('@lune/process')\nprocess.exit(3)\n",
    );

    let pass = run_luau_isolated(
        &exe(),
        &dir.path().join("tests/pass.luau"),
        dir.path(),
        LIMIT,
    )
    .unwrap();
    assert!(
        pass.status.success(),
        "stderr: {}",
        String::from_utf8_lossy(&pass.stderr)
    );
    assert!(String::from_utf8_lossy(&pass.stdout).contains("ok from luau"));

    let fail = run_luau_isolated(
        &exe(),
        &dir.path().join("tests/fail.luau"),
        dir.path(),
        LIMIT,
    )
    .unwrap();
    assert!(!fail.status.success());
    assert!(String::from_utf8_lossy(&fail.stderr).contains("boom"));

    let code = run_luau_isolated(
        &exe(),
        &dir.path().join("tests/code.luau"),
        dir.path(),
        LIMIT,
    )
    .unwrap();
    assert_eq!(code.status.code(), Some(3));
}

#[test]
fn missing_script_is_an_error_before_spawning() {
    let dir = tempfile::tempdir().unwrap();
    let err =
        run_luau_isolated(&exe(), &dir.path().join("nope.luau"), dir.path(), LIMIT).unwrap_err();
    assert!(matches!(err, ToolchainError::ScriptNotFound(_)));
}

#[test]
fn kills_a_script_that_never_ends() {
    let dir = tempfile::tempdir().unwrap();
    let script = dir.path().join("forever.luau");
    write(&script, "while true do end\n");
    let started = std::time::Instant::now();
    let err = run_luau_isolated(&exe(), &script, dir.path(), Duration::from_secs(2)).unwrap_err();
    assert!(matches!(err, ToolchainError::TimedOut(_)));
    assert!(started.elapsed() < Duration::from_secs(10));
}

#[test]
fn a_new_project_from_the_template_builds() {
    let parent = tempfile::TempDir::new().unwrap();
    let project = devloop_projects::create_project(parent.path(), "Template Check").unwrap();
    let out = parent.path().join("place.rbxl");
    build(&project.path, &out).unwrap();
    assert!(fs::metadata(&out).unwrap().len() > 0);
}
