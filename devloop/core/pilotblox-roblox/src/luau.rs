//! Cloud test (F5.9): runs a Luau script against a saved version of the
//! place on Roblox's servers, through Open Cloud's Luau Execution
//! (`universe.place.luau-execution-session:write` and `:read`), and reads the
//! result and the logs. Works on any operating system, so it covers Linux,
//! where there is no Studio.
//!
//! The script runs with the place's DataModel and engine APIs, DataStores
//! included, and changes to the DataModel are not saved; scripts of the place
//! do not start on their own and physics does not run. Limits: 5 minutes,
//! 4 MB of script, 10 unfinished tasks per place, 5 new tasks a minute.

use std::time::Duration;

use serde::Serialize;
use serde_json::{Value, json};

use crate::http::{Body, HttpError, Method, Request, Transport, error_message};
use crate::page::Polling;
use crate::vault::OpenCloudKey;

const CLOUD: &str = "https://apis.roblox.com/cloud/v2";
pub const MAX_SCRIPT_BYTES: usize = 4 * 1024 * 1024;
/// Logs kept for the agent.
const MAX_LOG_LINES: usize = 400;

#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum LuauError {
    #[error("the script is empty or over 4 MB")]
    BadScript,
    #[error(
        "the API key cannot run Luau on this place: add universe.place.luau-execution-session:write and :read for it"
    )]
    Forbidden,
    #[error("Roblox has too many cloud runs for this place right now; try again in a minute")]
    TooMany,
    #[error("Roblox answered {status}: {message}")]
    Api { status: u16, message: String },
    #[error("the cloud run did not finish in time")]
    Timeout,
    #[error(transparent)]
    Http(#[from] HttpError),
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct LogLine {
    /// OUTPUT, INFO, WARNING or ERROR.
    pub kind: String,
    pub message: String,
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct CloudRun {
    /// COMPLETE, FAILED or CANCELLED.
    pub state: String,
    pub passed: bool,
    pub results: Vec<Value>,
    /// SCRIPT_ERROR, DEADLINE_EXCEEDED... and its message.
    pub error: Option<(String, String)>,
    pub logs: Vec<LogLine>,
}

fn send(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    method: Method,
    url: &str,
    body: Body<'_>,
) -> Result<Value, LuauError> {
    let response = transport.send(&Request {
        bearer: None,
        method,
        url,
        api_key: Some(key.expose()),
        body,
    })?;
    match response.status {
        200..=299 => serde_json::from_str(&response.body).map_err(|_| LuauError::Api {
            status: response.status,
            message: "unreadable answer".into(),
        }),
        401 | 403 => Err(LuauError::Forbidden),
        429 => Err(LuauError::TooMany),
        status => Err(LuauError::Api {
            status,
            message: error_message(&response.body),
        }),
    }
}

/// The task's logs (structured), oldest first.
fn logs(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    path: &str,
) -> Result<Vec<LogLine>, LuauError> {
    let url = format!("{CLOUD}/{path}/logs?view=STRUCTURED&maxPageSize=10000");
    let page = send(transport, key, Method::Get, &url, Body::Empty)?;
    let mut out = Vec::new();
    for entry in page
        .get("luauExecutionSessionTaskLogs")
        .and_then(Value::as_array)
        .into_iter()
        .flatten()
    {
        for message in entry
            .get("structuredMessages")
            .and_then(Value::as_array)
            .into_iter()
            .flatten()
        {
            out.push(LogLine {
                kind: message
                    .get("messageType")
                    .and_then(Value::as_str)
                    .unwrap_or("OUTPUT")
                    .to_owned(),
                message: message
                    .get("message")
                    .and_then(Value::as_str)
                    .unwrap_or_default()
                    .to_owned(),
            });
        }
    }
    let skip = out.len().saturating_sub(MAX_LOG_LINES);
    Ok(out.split_off(skip))
}

/// Runs `script` on the given saved version and waits for it to end.
#[allow(clippy::too_many_arguments)]
pub fn run_cloud_test(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    universe_id: u64,
    place_id: u64,
    version: u64,
    script: &str,
    timeout: Duration,
    polling: Polling,
    sleep: &dyn Fn(Duration),
) -> Result<CloudRun, LuauError> {
    if script.trim().is_empty() || script.len() > MAX_SCRIPT_BYTES {
        return Err(LuauError::BadScript);
    }
    let seconds = timeout.as_secs().clamp(1, 300);
    let url = format!(
        "{CLOUD}/universes/{universe_id}/places/{place_id}/versions/{version}/luau-execution-session-tasks"
    );
    let body = json!({ "script": script, "timeout": format!("{seconds}s") }).to_string();
    let mut task = send(transport, key, Method::Post, &url, Body::Json(body))?;
    let path = task
        .get("path")
        .and_then(Value::as_str)
        .map(str::to_owned)
        .ok_or(LuauError::Api {
            status: 200,
            message: "the task has no path".into(),
        })?;
    let finished = |t: &Value| {
        matches!(
            t.get("state").and_then(Value::as_str),
            Some("COMPLETE" | "FAILED" | "CANCELLED")
        )
    };
    let mut attempts = 0;
    while !finished(&task) {
        if attempts >= polling.attempts {
            return Err(LuauError::Timeout);
        }
        attempts += 1;
        sleep(polling.interval);
        task = send(
            transport,
            key,
            Method::Get,
            &format!("{CLOUD}/{path}"),
            Body::Empty,
        )?;
    }
    let state = task
        .get("state")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_owned();
    let error = task.get("error").filter(|e| !e.is_null()).map(|e| {
        (
            e.get("code")
                .and_then(Value::as_str)
                .unwrap_or("ERROR")
                .to_owned(),
            e.get("message")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_owned(),
        )
    });
    let results = task
        .get("output")
        .and_then(|o| o.get("results"))
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default();
    let logs = logs(transport, key, &path).unwrap_or_default();
    // A test passes when the task completed and nothing was logged as an error.
    let passed = state == "COMPLETE" && error.is_none() && !logs.iter().any(|l| l.kind == "ERROR");
    Ok(CloudRun {
        state,
        passed,
        results,
        error,
        logs,
    })
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use super::*;
    use crate::http::Response;

    struct Scripted {
        answers: RefCell<Vec<(u16, String)>>,
        seen: RefCell<Vec<(Method, String, Option<String>)>>,
    }

    impl Scripted {
        fn new(answers: &[(u16, Value)]) -> Self {
            Self {
                answers: RefCell::new(
                    answers
                        .iter()
                        .rev()
                        .map(|(s, v)| (*s, v.to_string()))
                        .collect(),
                ),
                seen: RefCell::new(Vec::new()),
            }
        }
    }

    impl Transport for Scripted {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            let body = match &request.body {
                Body::Json(text) => Some(text.clone()),
                _ => None,
            };
            self.seen
                .borrow_mut()
                .push((request.method, request.url.to_owned(), body));
            let (status, body) = self.answers.borrow_mut().pop().expect("an answer");
            Ok(Response { status, body })
        }
    }

    fn key() -> OpenCloudKey {
        OpenCloudKey::parse("test-key-0123456789-abcdefghij").unwrap()
    }

    const PATH: &str = "universes/1/places/2/versions/7/luau-execution-sessions/s1/tasks/t1";

    #[test]
    fn creates_the_task_polls_it_and_reads_the_logs() {
        let net = Scripted::new(&[
            (200, json!({ "path": PATH, "state": "QUEUED" })),
            (200, json!({ "path": PATH, "state": "PROCESSING" })),
            (
                200,
                json!({ "path": PATH, "state": "COMPLETE", "output": { "results": [12, "ok"] } }),
            ),
            (
                200,
                json!({ "luauExecutionSessionTaskLogs": [{ "structuredMessages": [
                { "message": "12 passed, 0 failed", "messageType": "OUTPUT" },
                { "message": "slow fish", "messageType": "WARNING" }
            ] }] }),
            ),
        ]);
        let run = run_cloud_test(
            &net,
            &key(),
            1,
            2,
            7,
            "print('hi')",
            Duration::from_secs(90),
            Polling {
                interval: Duration::ZERO,
                attempts: 5,
            },
            &|_| {},
        )
        .unwrap();
        assert!(run.passed);
        assert_eq!(run.results, vec![json!(12), json!("ok")]);
        assert_eq!(
            run.logs[1],
            LogLine {
                kind: "WARNING".into(),
                message: "slow fish".into()
            }
        );
        let seen = net.seen.borrow();
        assert_eq!(seen[0].0, Method::Post);
        assert_eq!(
            seen[0].1,
            "https://apis.roblox.com/cloud/v2/universes/1/places/2/versions/7/luau-execution-session-tasks"
        );
        let body: Value = serde_json::from_str(seen[0].2.as_deref().unwrap()).unwrap();
        assert_eq!(body, json!({ "script": "print('hi')", "timeout": "90s" }));
        assert_eq!(
            seen[1].1,
            format!("https://apis.roblox.com/cloud/v2/{PATH}")
        );
        assert!(
            seen[3]
                .1
                .ends_with("/logs?view=STRUCTURED&maxPageSize=10000")
        );
    }

    #[test]
    fn script_errors_and_error_logs_fail_the_test() {
        let net = Scripted::new(&[
            (
                200,
                json!({ "path": PATH, "state": "FAILED", "error": { "code": "SCRIPT_ERROR", "message": "boom at line 3" } }),
            ),
            (200, json!({ "luauExecutionSessionTaskLogs": [] })),
        ]);
        let run = run_cloud_test(
            &net,
            &key(),
            1,
            2,
            7,
            "error('boom')",
            Duration::from_secs(60),
            Polling::default(),
            &|_| {},
        )
        .unwrap();
        assert!(!run.passed);
        assert_eq!(
            run.error,
            Some(("SCRIPT_ERROR".into(), "boom at line 3".into()))
        );

        let logged = Scripted::new(&[
            (200, json!({ "path": PATH, "state": "COMPLETE" })),
            (
                200,
                json!({ "luauExecutionSessionTaskLogs": [{ "structuredMessages": [{ "message": "FAIL fish", "messageType": "ERROR" }] }] }),
            ),
        ]);
        assert!(
            !run_cloud_test(
                &logged,
                &key(),
                1,
                2,
                7,
                "x()",
                Duration::from_secs(60),
                Polling::default(),
                &|_| {}
            )
            .unwrap()
            .passed
        );
    }

    #[test]
    fn refusals_timeouts_and_bad_scripts() {
        let forbidden = Scripted::new(&[(403, json!({ "message": "no" }))]);
        assert_eq!(
            run_cloud_test(
                &forbidden,
                &key(),
                1,
                2,
                7,
                "x",
                Duration::from_secs(5),
                Polling::default(),
                &|_| {}
            )
            .unwrap_err(),
            LuauError::Forbidden
        );
        let busy = Scripted::new(&[(429, json!({}))]);
        assert_eq!(
            run_cloud_test(
                &busy,
                &key(),
                1,
                2,
                7,
                "x",
                Duration::from_secs(5),
                Polling::default(),
                &|_| {}
            )
            .unwrap_err(),
            LuauError::TooMany
        );
        let slow = Scripted::new(&[
            (200, json!({ "path": PATH, "state": "QUEUED" })),
            (200, json!({ "path": PATH, "state": "PROCESSING" })),
        ]);
        assert_eq!(
            run_cloud_test(
                &slow,
                &key(),
                1,
                2,
                7,
                "x",
                Duration::from_secs(5),
                Polling {
                    interval: Duration::ZERO,
                    attempts: 1
                },
                &|_| {}
            )
            .unwrap_err(),
            LuauError::Timeout
        );
        let none = Scripted::new(&[]);
        assert_eq!(
            run_cloud_test(
                &none,
                &key(),
                1,
                2,
                7,
                "  ",
                Duration::from_secs(5),
                Polling::default(),
                &|_| {}
            )
            .unwrap_err(),
            LuauError::BadScript
        );
    }
}
