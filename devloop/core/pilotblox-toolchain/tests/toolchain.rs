// Test-only file: helpers outside #[test] functions may unwrap too.
#![allow(clippy::unwrap_used)]

use pilotblox_toolchain::{ToolchainError, build, run_luau_isolated};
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
    PathBuf::from(env!("CARGO_BIN_EXE_pilotblox-toolchain"))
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
    let project = pilotblox_projects::create_project(parent.path(), "Template Check").unwrap();
    let out = parent.path().join("place.rbxl");
    build(&project.path, &out).unwrap();
    assert!(fs::metadata(&out).unwrap().len() > 0);
}

mod checks {
    use super::*;
    use pilotblox_toolchain::checks::{Outcome, StepKind, check_build, check_format, check_tests};

    fn project() -> (tempfile::TempDir, PathBuf) {
        let parent = tempfile::TempDir::new().unwrap();
        let root = pilotblox_projects::create_project(parent.path(), "Checks")
            .unwrap()
            .path;
        (parent, root)
    }

    #[test]
    fn build_reports_success_and_failure() {
        let (parent, root) = project();
        let ok = check_build(&root, &parent.path().join("out.rbxl"));
        assert_eq!((ok.kind, ok.outcome), (StepKind::Build, Outcome::Passed));
        assert!(ok.summary.starts_with("place built"), "{}", ok.summary);

        fs::write(root.join("default.project.json"), "{ broken").unwrap();
        let bad = check_build(&root, &parent.path().join("bad.rbxl"));
        assert_eq!(bad.outcome, Outcome::Failed);
        assert_eq!(bad.diagnostics.len(), 1);
    }

    #[test]
    fn format_finds_fixes_and_reports_unparsable_files() {
        let (_parent, root) = project();
        let clean = check_format(&root, false);
        assert_eq!(clean.outcome, Outcome::Passed, "{:?}", clean.diagnostics);

        write(
            &root.join("src/shared/Messy.luau"),
            "local   x   =   1\nreturn    x\n",
        );
        write(&root.join("build/Ignored.luau"), "local   y=2");
        let messy = check_format(&root, false);
        assert_eq!(messy.outcome, Outcome::Failed);
        assert_eq!(messy.diagnostics.len(), 1);
        assert_eq!(
            messy.diagnostics[0].file.as_deref(),
            Some("src/shared/Messy.luau")
        );

        let fixed = check_format(&root, true);
        assert_eq!(fixed.outcome, Outcome::Passed);
        assert!(fixed.summary.starts_with("1 of"), "{}", fixed.summary);
        assert_eq!(
            fs::read_to_string(root.join("src/shared/Messy.luau")).unwrap(),
            "local x = 1\nreturn x\n"
        );

        write(&root.join("src/shared/Broken.luau"), "local function (\n");
        let broken = check_format(&root, true);
        assert_eq!(broken.outcome, Outcome::Failed);
        assert!(
            broken.diagnostics[0]
                .message
                .starts_with("could not be parsed")
        );
        assert_eq!(
            fs::read_to_string(root.join("src/shared/Broken.luau")).unwrap(),
            "local function (\n",
            "never rewrites what it cannot parse"
        );
    }

    #[test]
    fn tests_report_counts_failures_and_absence() {
        let (_parent, root) = project();
        let none = check_tests(&exe(), &root, Duration::from_secs(30));
        assert_eq!(none.outcome, Outcome::Skipped);

        write(
            &root.join("tests/run.luau"),
            "print(\"2 passed, 0 failed\")\n",
        );
        let passed = check_tests(&exe(), &root, Duration::from_secs(30));
        assert_eq!(
            (passed.outcome, passed.summary.as_str()),
            (Outcome::Passed, "2 passed, 0 failed")
        );
        assert!(passed.output.contains("2 passed"));

        write(
            &root.join("tests/run.luau"),
            "print(\"1 passed, 1 failed\")\nprint(\"FAIL: score adds up\")\n",
        );
        let failed = check_tests(&exe(), &root, Duration::from_secs(30));
        assert_eq!(
            failed.outcome,
            Outcome::Failed,
            "a reported failure fails even with exit code 0"
        );
        assert!(failed.output.contains("FAIL: score adds up"));

        write(&root.join("tests/run.luau"), "error(\"boom\")\n");
        let crashed = check_tests(&exe(), &root, Duration::from_secs(30));
        assert_eq!(crashed.outcome, Outcome::Failed);
        assert!(crashed.output.contains("boom"));

        write(&root.join("tests/run.luau"), "while true do end\n");
        let stuck = check_tests(&exe(), &root, Duration::from_secs(2));
        assert_eq!(stuck.outcome, Outcome::Failed);
        assert!(
            stuck.summary.contains("did not finish"),
            "{}",
            stuck.summary
        );
    }
}

mod lint {
    use super::*;
    use pilotblox_toolchain::checks::{Outcome, Severity};
    use pilotblox_toolchain::lint::check_lint;

    #[test]
    fn lint_warnings_pass_and_errors_fail() {
        let parent = tempfile::TempDir::new().unwrap();
        let root = pilotblox_projects::create_project(parent.path(), "Lint")
            .unwrap()
            .path;
        let clean = check_lint(&root);
        assert_eq!(clean.outcome, Outcome::Passed, "{:?}", clean.diagnostics);
        assert!(clean.diagnostics.is_empty(), "{:?}", clean.diagnostics);

        write(
            &root.join("src/shared/Unused.luau"),
            "local unused = 1\nlocal part = Instance.new(\"Part\")\nreturn part\n",
        );
        let warned = check_lint(&root);
        assert_eq!(warned.outcome, Outcome::Passed);
        let warning = &warned.diagnostics[0];
        assert_eq!(
            (warning.severity, warning.file.as_deref(), warning.line),
            (Severity::Warning, Some("src/shared/Unused.luau"), Some(1))
        );
        assert!(
            warning.message.starts_with("[unused_variable]"),
            "{}",
            warning.message
        );

        write(
            &root.join("src/shared/Bad.luau"),
            "\n\nreturn notDefinedAnywhere()\n",
        );
        let failed = check_lint(&root);
        assert_eq!(failed.outcome, Outcome::Failed);
        let error = failed
            .diagnostics
            .iter()
            .find(|d| d.severity == Severity::Error)
            .unwrap();
        assert_eq!(
            (error.file.as_deref(), error.line),
            (Some("src/shared/Bad.luau"), Some(3))
        );
        assert!(
            error.message.contains("undefined_variable"),
            "{}",
            error.message
        );

        write(&root.join("src/shared/Bad.luau"), "local function (\n");
        assert!(
            check_lint(&root)
                .diagnostics
                .iter()
                .any(|d| d.message.starts_with("parse error"))
        );

        write(
            &root.join("selene.toml"),
            "std = \"roblox\"\n[lints]\nunused_variable = \"allow\"\n",
        );
        fs::remove_file(root.join("src/shared/Bad.luau")).unwrap();
        assert!(
            check_lint(&root).diagnostics.is_empty(),
            "project selene.toml honoured"
        );
    }

    #[test]
    fn bait_buddy_lints_like_the_selene_cli() {
        // The selene 0.32 CLI reports 0 errors and 0 warnings for this game.
        let game: PathBuf = [env!("CARGO_MANIFEST_DIR"), "../../../games/06-bait-buddy"]
            .iter()
            .collect();
        let step = check_lint(&game);
        assert_eq!(step.outcome, Outcome::Passed, "{:?}", step.diagnostics);
        assert!(step.diagnostics.is_empty(), "{:#?}", step.diagnostics);
        println!("{} in {} ms", step.summary, step.millis);
    }
}

/// F5.11: the agent can write the tests PilotBlox runs, so a test may not start
/// programs, reach the network, read the environment or touch files outside the
/// project (or its `.git`).
#[test]
fn tests_cannot_leave_the_project() {
    let outer = tempfile::tempdir().unwrap();
    let project = outer.path().join("game");
    write(&project.join("data.json"), "{\"fish\": 3}");
    write(&outer.path().join("secret.txt"), "not for tests");
    write(
        &outer.path().join("outside.luau"),
        "return 'outside'
",
    );
    fs::create_dir_all(project.join(".git")).unwrap();
    let secret = outer.path().join("secret.txt");
    let script = format!(
        r#"
local fs = require("@lune/fs")
local process = require("@lune/process")
local function refused(label, f)
    local ok = pcall(f)
    print(label .. "=" .. (ok and "allowed" or "refused"))
end
print("inside=" .. fs.readFile("data.json"))
refused("parent", function() return fs.readFile("../secret.txt") end)
refused("absolute", function() return fs.readFile([[{}]]) end)
refused("git", function() return fs.writeFile(".git/config", "[core]") end)
refused("exec", function() return process.exec("whoami") end)
refused("create", function() return process.create("whoami") end)
refused("net", function() return require("@lune/net") end)
refused("require-outside", function() return require("../outside") end)
local count = 0
for _ in process.env do count += 1 end
print("env=" .. count)
fs.writeDir("out")
fs.writeFile("out/result.txt", "ok")
print("write-inside=" .. fs.readFile("out/result.txt"))
"#,
        secret.display()
    );
    write(&project.join("tests/run.luau"), &script);
    let out = run_luau_isolated(&exe(), &project.join("tests/run.luau"), &project, LIMIT).unwrap();
    let stdout = String::from_utf8_lossy(&out.stdout);
    assert!(
        out.status.success(),
        "stderr: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    for line in [
        "inside={\"fish\": 3}",
        "parent=refused",
        "absolute=refused",
        "git=refused",
        "exec=refused",
        "create=refused",
        "net=refused",
        "require-outside=refused",
        "env=0",
        "write-inside=ok",
    ] {
        assert!(stdout.contains(line), "missing {line} in:\n{stdout}");
    }
    assert!(!project.join(".git/config").exists());
}

/// F5.11: a Rojo `$path` (here, or in a nested project file) may not pull in files from outside the project.
#[test]
fn rojo_paths_must_stay_in_the_project() {
    let outer = tempfile::tempdir().unwrap();
    let project = outer.path().join("game");
    write(&outer.path().join("secret/key.luau"), "return 'secret'\n");
    write(&project.join("src/main.luau"), "return 1\n");
    let project_json = |path: &str| {
        format!(
            r#"{{ "name": "G", "tree": {{ "$className": "DataModel", "ReplicatedStorage": {{ "$path": "{path}" }} }} }}"#
        )
    };

    write(&project.join("default.project.json"), &project_json("src"));
    assert!(build(&project, &project.join("out.rbxl")).is_ok());

    write(
        &project.join("default.project.json"),
        &project_json("../secret"),
    );
    let err = build(&project, &project.join("out.rbxl")).unwrap_err();
    assert!(matches!(err, ToolchainError::OutsideProject(_)), "{err}");

    let absolute = outer
        .path()
        .join("secret")
        .display()
        .to_string()
        .replace('\\', "/");
    write(
        &project.join("default.project.json"),
        &project_json(&absolute),
    );
    assert!(matches!(
        build(&project, &project.join("out.rbxl")).unwrap_err(),
        ToolchainError::OutsideProject(_)
    ));

    // Through a nested project file inside the folder.
    write(
        &project.join("nested.project.json"),
        r#"{ "name": "N", "tree": { "$path": "../secret" } }"#,
    );
    write(
        &project.join("default.project.json"),
        &project_json("nested.project.json"),
    );
    assert!(matches!(
        build(&project, &project.join("out.rbxl")).unwrap_err(),
        ToolchainError::OutsideProject(_)
    ));
}
