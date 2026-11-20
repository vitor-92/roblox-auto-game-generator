//! Keeps this computer connected to PilotBlox's server while it is signed in.
//!
//! A background thread: no session, wait; session, open the bridge with the
//! access token and serve tool calls until it closes; on failure, wait 1, 2,
//! 4, 8, 16, then 30 s and try again. The state is shown in the sidebar.
//! Until the server's sessions pick a project (F2.6), tool calls are
//! answered with `no_project`.

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use pilotblox_bridge::{BridgeError, retry_delay};
use serde::Serialize;

/// What the sidebar shows.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(tag = "state", rename_all = "snake_case")]
pub enum BridgeState {
    SignedOut,
    Connecting,
    /// `since`: seconds since the Unix epoch.
    Connected {
        since: u64,
    },
    Retrying {
        attempt: u32,
        wait_seconds: u64,
        reason: String,
    },
}

pub type SharedState = Arc<Mutex<BridgeState>>;

/// A connection that lasted this long resets the retry delays.
const STABLE: Duration = Duration::from_secs(60);
/// How often a signed-out supervisor looks for a session again.
const SIGNED_OUT_POLL: Duration = Duration::from_secs(3);

/// `https://host` becomes `wss://host/bridge`; local `http://` becomes `ws://`.
pub fn bridge_url(server: &str) -> String {
    let server = server.trim_end_matches('/');
    let ws = if let Some(rest) = server.strip_prefix("https://") {
        format!("wss://{rest}")
    } else if let Some(rest) = server.strip_prefix("http://") {
        format!("ws://{rest}")
    } else {
        server.to_owned()
    };
    format!("{ws}/bridge")
}

/// The answer to a tool call while no session has chosen a project.
pub fn no_project_reply(request: &str) -> String {
    let id = serde_json::from_str::<serde_json::Value>(request)
        .ok()
        .and_then(|v| v.get("id").cloned())
        .unwrap_or(serde_json::Value::Null);
    serde_json::json!({
        "id": id,
        "ok": false,
        "error": { "code": "no_project", "message": "no project is open for the agent on this computer" }
    })
    .to_string()
}

fn set(state: &SharedState, value: BridgeState) {
    if let Ok(mut current) = state.lock() {
        *current = value;
    }
}

fn now_seconds() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or_default()
}

/// What one connection attempt needs from the outside world; replaced in tests.
pub trait Link {
    /// A valid access token, `None` when signed out. `fresh` forces a renewal.
    fn token(&mut self, fresh: bool) -> Result<Option<String>, String>;
    /// Connects and serves until the connection ends; calls `on_open` when open.
    fn serve(&mut self, token: &str, on_open: &mut dyn FnMut()) -> Result<(), BridgeError>;
    fn sleep(&mut self, duration: Duration);
}

/// The supervisor loop; returns when `stop` is set.
pub fn run(link: &mut dyn Link, state: &SharedState, stop: &AtomicBool) {
    let mut attempt: u32 = 0;
    let mut fresh = false;
    while !stop.load(Ordering::Relaxed) {
        let token = match link.token(fresh) {
            Ok(Some(token)) => token,
            Ok(None) => {
                set(state, BridgeState::SignedOut);
                attempt = 0;
                link.sleep(SIGNED_OUT_POLL);
                continue;
            }
            Err(reason) => {
                let wait = retry_delay(attempt);
                set(
                    state,
                    BridgeState::Retrying {
                        attempt,
                        wait_seconds: wait.as_secs(),
                        reason,
                    },
                );
                attempt = attempt.saturating_add(1);
                link.sleep(wait);
                continue;
            }
        };
        fresh = false;
        set(state, BridgeState::Connecting);
        let started = Instant::now();
        let result = link.serve(&token, &mut || {
            set(
                state,
                BridgeState::Connected {
                    since: now_seconds(),
                },
            )
        });
        if started.elapsed() >= STABLE {
            attempt = 0;
        }
        let reason = match result {
            // Closed by the server (signed out elsewhere, redeploy, replaced):
            // check the session again right away.
            Ok(()) => {
                attempt = 0;
                continue;
            }
            // The token was refused: renew it once before backing off.
            Err(BridgeError::Unauthorized) => {
                fresh = true;
                "the server refused the session".to_owned()
            }
            Err(error) => error.to_string(),
        };
        let wait = retry_delay(attempt);
        set(
            state,
            BridgeState::Retrying {
                attempt,
                wait_seconds: wait.as_secs(),
                reason,
            },
        );
        attempt = attempt.saturating_add(1);
        link.sleep(wait);
    }
}

#[cfg(test)]
mod tests {
    use std::collections::VecDeque;

    use super::*;

    enum Step {
        Token(Result<Option<String>, String>),
        Serve(Result<(), BridgeError>, bool),
    }

    struct Script {
        steps: VecDeque<Step>,
        sleeps: Vec<u64>,
        fresh_asked: Vec<bool>,
        seen_states: Vec<BridgeState>,
        state: SharedState,
        stop: Arc<AtomicBool>,
    }

    impl Link for Script {
        fn token(&mut self, fresh: bool) -> Result<Option<String>, String> {
            self.fresh_asked.push(fresh);
            match self.steps.pop_front() {
                Some(Step::Token(answer)) => answer,
                _ => {
                    self.stop.store(true, Ordering::Relaxed);
                    Ok(None)
                }
            }
        }
        fn serve(&mut self, _token: &str, on_open: &mut dyn FnMut()) -> Result<(), BridgeError> {
            self.seen_states.push(self.state.lock().unwrap().clone());
            match self.steps.pop_front() {
                Some(Step::Serve(result, opened)) => {
                    if opened {
                        on_open();
                        self.seen_states.push(self.state.lock().unwrap().clone());
                    }
                    result
                }
                _ => panic!("unexpected serve"),
            }
        }
        fn sleep(&mut self, duration: Duration) {
            self.sleeps.push(duration.as_secs());
            self.seen_states.push(self.state.lock().unwrap().clone());
        }
    }

    fn script(steps: Vec<Step>) -> Script {
        Script {
            steps: steps.into(),
            sleeps: Vec::new(),
            fresh_asked: Vec::new(),
            seen_states: Vec::new(),
            state: Arc::new(Mutex::new(BridgeState::SignedOut)),
            stop: Arc::new(AtomicBool::new(false)),
        }
    }

    fn go(mut s: Script) -> Script {
        let state = s.state.clone();
        let stop = s.stop.clone();
        run(&mut s, &state, &stop);
        s
    }

    fn token() -> Step {
        Step::Token(Ok(Some("t".into())))
    }

    #[test]
    fn connects_reports_and_backs_off_on_failures() {
        let s = go(script(vec![
            token(),
            Step::Serve(Err(BridgeError::Silent(Duration::from_secs(90))), true),
            token(),
            Step::Serve(Err(BridgeError::Silent(Duration::from_secs(90))), false),
            token(),
            Step::Serve(Ok(()), true),
            Step::Token(Ok(None)),
        ]));
        assert_eq!(s.seen_states[0], BridgeState::Connecting);
        assert!(matches!(s.seen_states[1], BridgeState::Connected { .. }));
        assert!(matches!(
            s.seen_states[2],
            BridgeState::Retrying {
                attempt: 0,
                wait_seconds: 1,
                ..
            }
        ));
        assert!(matches!(
            s.seen_states[4],
            BridgeState::Retrying {
                attempt: 1,
                wait_seconds: 2,
                ..
            }
        ));
        // A clean close checks the session again at once; signed out polls
        // (the last 3 is the script ending, which also reads as signed out).
        assert_eq!(s.sleeps, [1, 2, 3, 3]);
        assert_eq!(s.seen_states.last(), Some(&BridgeState::SignedOut));
    }

    #[test]
    fn a_refused_token_is_renewed_before_backing_off() {
        let s = go(script(vec![
            token(),
            Step::Serve(Err(BridgeError::Unauthorized), false),
            token(),
            Step::Serve(Ok(()), true),
        ]));
        assert_eq!(&s.fresh_asked[..2], [false, true]);
        assert_eq!(s.sleeps[0], 1);
    }

    #[test]
    fn token_errors_back_off_too() {
        let s = go(script(vec![
            Step::Token(Err("offline".into())),
            Step::Token(Err("offline".into())),
            Step::Token(Ok(None)),
        ]));
        // The trailing 3 is the script ending, read as signed out.
        assert_eq!(s.sleeps, [1, 2, 3, 3]);
        assert!(
            matches!(&s.seen_states[0], BridgeState::Retrying { reason, .. } if reason == "offline")
        );
    }

    #[test]
    fn urls_and_placeholder_replies() {
        assert_eq!(
            bridge_url("https://x.up.railway.app/"),
            "wss://x.up.railway.app/bridge"
        );
        assert_eq!(
            bridge_url("http://127.0.0.1:4410"),
            "ws://127.0.0.1:4410/bridge"
        );
        let reply: serde_json::Value = serde_json::from_str(&no_project_reply(
            r#"{"id":"c7","tool":"read_file","input":{}}"#,
        ))
        .unwrap();
        assert_eq!(reply["id"], "c7");
        assert_eq!(reply["ok"], false);
        assert_eq!(reply["error"]["code"], "no_project");
        assert!(
            serde_json::from_str::<serde_json::Value>(&no_project_reply("garbage")).unwrap()["id"]
                .is_null()
        );
    }
}
