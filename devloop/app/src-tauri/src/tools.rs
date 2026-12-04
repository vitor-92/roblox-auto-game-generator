//! The app's full tool list: the file tools of `pilotblox-core`, plus the ones
//! that need the toolchain and git (`run_checks`, `git_status`, `git_commit`).
//! Same envelope and error shape as `pilotblox_core::tools`. `git_commit` is
//! sent by the server's session at the end of a cycle, never by the model.

use std::path::Path;
use std::time::Duration;

use pilotblox_core::project::ProjectRoot;
use pilotblox_projects::Repo;
use pilotblox_toolchain::checks::{check_build, check_format, check_tests};
use pilotblox_toolchain::lint::check_lint;
use serde_json::{Value, json};

fn error(id: &Value, code: &str, message: impl ToString) -> String {
    json!({ "id": id, "ok": false, "error": { "code": code, "message": message.to_string() } })
        .to_string()
}

fn ok(id: &Value, output: Value) -> String {
    json!({ "id": id, "ok": true, "output": output }).to_string()
}

/// Answers one request for the project at `root`.
pub fn handle(root: &ProjectRoot, toolchain_exe: &Path, raw: &str) -> String {
    let Ok(request) = serde_json::from_str::<Value>(raw) else {
        return pilotblox_core::tools::handle_message(root, raw);
    };
    let id = request.get("id").cloned().unwrap_or(Value::Null);
    let input = request.get("input").cloned().unwrap_or(Value::Null);
    match request.get("tool").and_then(Value::as_str) {
        Some("run_checks") => run_checks(&id, root, toolchain_exe),
        Some("git_status") => git_status(&id, root),
        Some("git_commit") => git_commit(&id, root, &input),
        Some(tool @ ("studio_state" | "studio_play" | "studio_output")) => {
            studio_tool(&id, root, tool, &input)
        }
        Some("showcase_take") => showcase_take(&id, root, &input),
        _ => pilotblox_core::tools::handle_message(root, raw),
    }
}

fn run_checks(id: &Value, root: &ProjectRoot, toolchain_exe: &Path) -> String {
    let dir = root.path();
    let folder = dir
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_else(|| "place".to_owned());
    let place = dir.join("build").join(format!("{folder}.rbxl"));
    if let Err(e) = std::fs::create_dir_all(dir.join("build")) {
        return error(id, "io", e);
    }
    let steps = vec![
        check_build(dir, &place),
        check_format(dir, false),
        check_lint(dir),
        check_tests(toolchain_exe, dir, Duration::from_secs(120)),
    ];
    let passed = steps
        .iter()
        .all(|s| s.outcome != pilotblox_toolchain::checks::Outcome::Failed);
    ok(id, json!({ "passed": passed, "steps": steps }))
}

/// One take of a showcase scene (the agent's study of a game for TikTok clips).
fn showcase_take(id: &Value, root: &ProjectRoot, input: &Value) -> String {
    let place_id = pilotblox_projects::ProjectSettings::load(root.path())
        .ok()
        .and_then(|s| s.place_id);
    let scene = input.get("scene").and_then(Value::as_str).unwrap_or("");
    match crate::showcase::agent_take(root.path(), place_id, scene) {
        Ok(output) => ok(id, output),
        Err(message) => error(id, "showcase_failed", message),
    }
}

/// Roblox Studio (F5.8): the window of this game, picked by the place id in `pilotblox.json`.
fn studio_tool(id: &Value, root: &ProjectRoot, tool: &str, input: &Value) -> String {
    let place_id = pilotblox_projects::ProjectSettings::load(root.path())
        .ok()
        .and_then(|s| s.place_id);
    let result = match tool {
        "studio_state" => crate::studio::state(place_id),
        "studio_play" => match input.get("action").and_then(Value::as_str) {
            Some("start") => crate::studio::play(place_id, true, Some(root.path())),
            Some("stop") => crate::studio::play(place_id, false, None),
            _ => {
                return error(id, "bad_request", "action must be start or stop");
            }
        },
        _ => crate::studio::output(place_id),
    };
    match result {
        Ok(output) => ok(id, output),
        Err(e) => error(id, e.code, e.message),
    }
}

fn repo(root: &ProjectRoot) -> Result<Repo, String> {
    match Repo::open(root.path()) {
        Ok(Some(repo)) => Ok(repo),
        Ok(None) => Err("the project has no git history".to_owned()),
        Err(e) => Err(e.to_string()),
    }
}

fn git_status(id: &Value, root: &ProjectRoot) -> String {
    let repo = match repo(root) {
        Ok(repo) => repo,
        Err(message) => return error(id, "no_repository", message),
    };
    match (repo.working_changes(), repo.history(5)) {
        (Ok(changes), Ok(history)) => ok(id, json!({ "changes": changes, "recent": history })),
        (Err(e), _) | (_, Err(e)) => error(id, "git", e),
    }
}

fn git_commit(id: &Value, root: &ProjectRoot, input: &Value) -> String {
    let message = input
        .get("message")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .trim();
    if message.is_empty() || message.len() > 2000 {
        return error(id, "bad_request", "message must have 1 to 2000 characters");
    }
    let repo = match repo(root) {
        Ok(repo) => repo,
        Err(message) => return error(id, "no_repository", message),
    };
    match repo.commit_all(message) {
        Ok(commit) => ok(id, json!({ "commit": commit })),
        Err(e) => error(id, "git", e),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn project() -> (tempfile::TempDir, ProjectRoot) {
        let parent = tempfile::TempDir::new().unwrap();
        let made = pilotblox_projects::create_project(parent.path(), "Tools").unwrap();
        let root = ProjectRoot::new(&made.path).unwrap();
        (parent, root)
    }

    fn call(root: &ProjectRoot, tool: &str, input: Value) -> Value {
        let raw = json!({ "id": "9", "tool": tool, "input": input }).to_string();
        serde_json::from_str(&handle(root, Path::new("missing-toolchain"), &raw)).unwrap()
    }

    #[test]
    fn file_tools_pass_through_to_the_core() {
        let (_p, root) = project();
        let written = call(
            &root,
            "write_file",
            json!({ "path": "src/shared/New.luau", "content": "return 1\n" }),
        );
        assert_eq!(written["ok"], true);
        assert_eq!(
            call(&root, "search_text", json!({ "query": "return 1" }))["output"]["results"][0]["path"],
            "src/shared/New.luau"
        );
        assert_eq!(
            call(&root, "run_shell", json!({}))["error"]["code"],
            "unknown_tool"
        );
    }

    #[test]
    fn git_status_and_commit() {
        let (_p, root) = project();
        std::fs::write(
            root.path().join("src/shared/Config.luau"),
            "return { speed = 2 }\n",
        )
        .unwrap();
        let status = call(&root, "git_status", json!({}));
        assert_eq!(
            status["output"]["changes"][0]["path"],
            "src/shared/Config.luau"
        );
        assert_eq!(status["output"]["recent"][0]["summary"], "Create project");
        assert_eq!(
            call(&root, "git_commit", json!({ "message": "  " }))["error"]["code"],
            "bad_request"
        );
        let commit = call(&root, "git_commit", json!({ "message": "Cycle 1: speed" }));
        assert_eq!(commit["output"]["commit"]["summary"], "Cycle 1: speed");
        assert!(
            call(&root, "git_commit", json!({ "message": "again" }))["output"]["commit"].is_null(),
            "nothing to commit"
        );
    }

    #[test]
    fn checks_report_every_step() {
        let (_p, root) = project();
        let checks = call(&root, "run_checks", json!({}));
        let kinds: Vec<&str> = checks["output"]["steps"]
            .as_array()
            .unwrap()
            .iter()
            .map(|s| s["kind"].as_str().unwrap())
            .collect();
        assert_eq!(kinds, ["build", "format", "lint", "test"]);
        assert_eq!(checks["output"]["passed"], true, "{checks}");
    }

    #[test]
    fn folders_without_git_say_so() {
        let dir = tempfile::TempDir::new().unwrap();
        let root = ProjectRoot::new(dir.path()).unwrap();
        assert_eq!(
            call(&root, "git_status", json!({}))["error"]["code"],
            "no_repository"
        );
    }
}
