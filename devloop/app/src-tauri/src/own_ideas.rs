//! Ideas on the creator's own Claude plan. The server writes and scores the
//! idea as usual, but hands each model call to the app: this module follows
//! the idea's job, runs every waiting call in Claude Code (`claude -p` with a
//! JSON schema and none of its tools) and sends the JSON back. Nothing is
//! charged in credits; the work counts in the creator's Claude plan.

use crate::own_claude::command;
use serde_json::{Value, json};
use std::collections::HashSet;
use std::ffi::OsString;
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::process::Stdio;
use std::sync::Arc;
use std::time::{Duration, Instant};

/// What the follower needs from the rest of the app.
pub trait IdeaHost: Send + Sync {
    /// `GET /ideas/jobs/{id}` on PilotBlox's server.
    fn job(&self, id: &str) -> Result<Value, String>;
    /// `POST /ideas/jobs/{job}/steps/{step}` on PilotBlox's server.
    fn answer(&self, job: &str, step: &str, body: Value) -> Result<(), String>;
}

/// One model call the server is waiting for.
#[derive(Debug, Clone, PartialEq)]
pub struct Step {
    pub id: String,
    pub system: String,
    pub user: String,
    pub schema: Value,
}

/// An id as the server writes them (a UUID).
pub fn valid_id(id: &str) -> bool {
    id.len() == 36 && id.chars().all(|c| c.is_ascii_hexdigit() || c == '-')
}

/// The calls a job is waiting for, skipping anything malformed.
pub fn steps_of(job: &Value) -> Vec<Step> {
    job.get("steps")
        .and_then(Value::as_array)
        .map(|steps| {
            steps
                .iter()
                .filter_map(|s| {
                    let id = s.get("id")?.as_str().filter(|id| valid_id(id))?;
                    Some(Step {
                        id: id.to_owned(),
                        system: s.get("system")?.as_str()?.to_owned(),
                        user: s.get("user")?.as_str()?.to_owned(),
                        schema: s.get("schema").filter(|v| v.is_object())?.clone(),
                    })
                })
                .collect()
        })
        .unwrap_or_default()
}

/// The arguments for one call: JSON out, shaped by the schema, no tools, none
/// of the creator's own Claude Code settings. The request goes in on stdin.
pub fn step_args(system_file: &Path, schema: &Value) -> Vec<OsString> {
    let mut args: Vec<OsString> = [
        "-p",
        "--output-format",
        "json",
        "--json-schema",
        &schema.to_string(),
        "--tools",
        "",
        "--strict-mcp-config",
        "--setting-sources",
        "",
        "--no-session-persistence",
        // The structured answer takes a turn of its own.
        "--max-turns",
        "4",
    ]
    .iter()
    .map(OsString::from)
    .collect();
    args.push("--system-prompt-file".into());
    args.push(system_file.into());
    args
}

/// What goes back to the server for Claude Code's output: `{ answer }`, or
/// `{ error, message }` with the plan's limit or a sign-in problem told apart.
pub fn read_answer(output: &str) -> Value {
    let parsed = output
        .lines()
        .rev()
        .find_map(|line| serde_json::from_str::<Value>(line.trim()).ok())
        .filter(Value::is_object);
    let Some(result) = parsed else {
        return failure(output);
    };
    if let Some(answer) = result.get("structured_output").filter(|v| v.is_object())
        && result.get("is_error").and_then(Value::as_bool) != Some(true)
    {
        return json!({ "answer": answer });
    }
    failure(
        result
            .get("result")
            .and_then(Value::as_str)
            .unwrap_or(output),
    )
}

fn failure(text: &str) -> Value {
    let lower = text.to_lowercase();
    let code = if lower.contains("limit") && (lower.contains("hit") || lower.contains("reset")) {
        "claude_limit"
    } else if lower.contains("log in") || lower.contains("login") || lower.contains("not logged") {
        "claude_signed_out"
    } else {
        "failed"
    };
    let message: String = text.trim().chars().take(300).collect();
    json!({ "error": code, "message": message })
}

/// The longest one call may take before the app gives up on it.
const STEP_LIMIT: Duration = Duration::from_secs(9 * 60);

/// Runs one call in Claude Code and returns what goes back to the server.
pub fn run_step(program: &Path, work_dir: &Path, step: &Step) -> Value {
    let system_file = work_dir.join(format!("{}.md", step.id));
    if let Err(e) =
        std::fs::create_dir_all(work_dir).and_then(|()| std::fs::write(&system_file, &step.system))
    {
        return failure(&e.to_string());
    }
    let mut cmd = command(program);
    cmd.args(step_args(&system_file, &step.schema))
        .current_dir(work_dir)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    let answer = match cmd.spawn() {
        Err(e) => json!({ "error": "claude_missing", "message": e.to_string() }),
        Ok(mut child) => {
            if let Some(mut stdin) = child.stdin.take() {
                let _ = stdin.write_all(step.user.as_bytes());
            }
            let mut stdout = child.stdout.take();
            let mut stderr = child.stderr.take();
            let reader = std::thread::spawn(move || {
                let mut text = String::new();
                if let Some(out) = stdout.as_mut() {
                    let _ = out.read_to_string(&mut text);
                }
                let mut err = String::new();
                if let Some(e) = stderr.as_mut() {
                    let _ = e.read_to_string(&mut err);
                }
                (text, err)
            });
            let start = Instant::now();
            loop {
                match child.try_wait() {
                    Ok(Some(_)) => break,
                    Ok(None) if start.elapsed() < STEP_LIMIT => {
                        std::thread::sleep(Duration::from_millis(200))
                    }
                    _ => {
                        let _ = child.kill();
                        let _ = child.wait();
                        break;
                    }
                }
            }
            match reader.join() {
                Ok((text, _)) if !text.trim().is_empty() => read_answer(&text),
                Ok((_, err)) => failure(if err.trim().is_empty() {
                    "Claude Code gave no answer"
                } else {
                    &err
                }),
                Err(_) => failure("Claude Code gave no answer"),
            }
        }
    };
    let _ = std::fs::remove_file(&system_file);
    answer
}

/// How long an idea is followed at most (the server gives up on a call after 10 minutes).
const FOLLOW_LIMIT: Duration = Duration::from_secs(40 * 60);

/// Follows one idea until it is done or failed, answering each call once.
/// Runs on its own thread; never panics.
pub fn follow(host: Arc<dyn IdeaHost>, program: PathBuf, work_dir: PathBuf, job_id: String) {
    let start = Instant::now();
    let mut seen: HashSet<String> = HashSet::new();
    let mut misses = 0;
    while start.elapsed() < FOLLOW_LIMIT {
        match host.job(&job_id) {
            Ok(job) => {
                misses = 0;
                if matches!(
                    job.get("stage").and_then(Value::as_str),
                    Some("done" | "failed")
                ) {
                    break;
                }
                for step in steps_of(&job) {
                    if !seen.insert(step.id.clone()) {
                        continue;
                    }
                    // Scorers run side by side, like on the server.
                    let host = host.clone();
                    let program = program.clone();
                    let work_dir = work_dir.clone();
                    let job_id = job_id.clone();
                    std::thread::spawn(move || {
                        let body = run_step(&program, &work_dir, &step);
                        let _ = host.answer(&job_id, &step.id, body);
                    });
                }
            }
            Err(_) => {
                misses += 1;
                if misses > 30 {
                    break;
                }
            }
        }
        std::thread::sleep(Duration::from_secs(1));
    }
    let _ = std::fs::remove_dir_all(&work_dir);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_only_well_formed_steps() {
        let id = "0b7d6c1e-2f4a-4c55-9a51-7f3e8c2d1a90";
        let job = json!({ "steps": [
            { "id": id, "system": "s", "user": "u", "schema": { "type": "object" } },
            { "id": "../x", "system": "s", "user": "u", "schema": { "type": "object" } },
            { "id": id, "system": "s", "user": "u", "schema": "nope" },
        ] });
        let steps = steps_of(&job);
        assert_eq!(steps.len(), 1);
        assert_eq!(steps[0].id, id);
        assert!(steps_of(&json!({ "stage": "done" })).is_empty());
    }

    #[test]
    fn arguments_turn_off_tools_and_settings_and_ask_for_json() {
        let args: Vec<String> = step_args(Path::new("s.md"), &json!({ "type": "object" }))
            .into_iter()
            .map(|a| a.to_string_lossy().into_owned())
            .collect();
        let after = |flag: &str| args[args.iter().position(|a| a == flag).unwrap() + 1].clone();
        assert_eq!(after("--output-format"), "json");
        assert_eq!(after("--json-schema"), r#"{"type":"object"}"#);
        assert_eq!(after("--tools"), "");
        assert_eq!(after("--setting-sources"), "");
        assert_eq!(after("--system-prompt-file"), "s.md");
        assert!(args.contains(&"--no-session-persistence".to_owned()));
    }

    #[test]
    fn answers_with_the_structured_output_or_the_reason_it_failed() {
        let ok = r#"{"type":"result","is_error":false,"result":"{}","structured_output":{"title":"Lantern Drift"}}"#;
        assert_eq!(
            read_answer(ok),
            json!({ "answer": { "title": "Lantern Drift" } })
        );
        let limit =
            r#"{"type":"result","is_error":true,"result":"You've hit your limit · resets 3pm"}"#;
        assert_eq!(read_answer(limit)["error"], "claude_limit");
        assert_eq!(
            read_answer("Not logged in · Please run /login")["error"],
            "claude_signed_out"
        );
        assert_eq!(read_answer("garbage")["error"], "failed");
    }
}
