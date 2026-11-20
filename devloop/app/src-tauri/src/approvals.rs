//! Actions with an effect outside the computer (publishing, creating
//! products) wait here for the creator's click. The server can ask; only the
//! screen can say yes. One request at a time: the agent waits for the answer.

use std::sync::{Condvar, Mutex};
use std::time::{Duration, Instant};

use serde::Serialize;

/// How long a request waits before it counts as declined.
pub const APPROVAL_TIMEOUT: Duration = Duration::from_secs(15 * 60);

/// What the confirmation dialog shows.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ApprovalRequest {
    pub id: u64,
    /// `publish_saved`, `publish_live`, `create_products`.
    pub kind: String,
    /// The project's folder name, for the title.
    pub project: String,
    /// Lines describing exactly what will happen.
    pub details: Vec<String>,
    /// Why the agent wants it (its own words, shown as given).
    pub reason: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Decision {
    Approved,
    Declined,
    TimedOut,
}

#[derive(Default)]
struct Slot {
    next_id: u64,
    pending: Option<ApprovalRequest>,
    answer: Option<(u64, bool)>,
}

#[derive(Default)]
pub struct Approvals {
    slot: Mutex<Slot>,
    changed: Condvar,
}

impl Approvals {
    /// Shows the request and blocks until the creator answers or `timeout`.
    pub fn request(&self, mut request: ApprovalRequest, timeout: Duration) -> Decision {
        let Ok(mut slot) = self.slot.lock() else {
            return Decision::Declined;
        };
        slot.next_id += 1;
        request.id = slot.next_id;
        let id = request.id;
        slot.pending = Some(request);
        slot.answer = None;
        let deadline = Instant::now() + timeout;
        loop {
            if let Some((answered, approve)) = slot.answer
                && answered == id
            {
                slot.pending = None;
                slot.answer = None;
                return if approve {
                    Decision::Approved
                } else {
                    Decision::Declined
                };
            }
            let now = Instant::now();
            if now >= deadline {
                slot.pending = None;
                return Decision::TimedOut;
            }
            slot = match self.changed.wait_timeout(slot, deadline - now) {
                Ok((guard, _)) => guard,
                Err(_) => return Decision::Declined,
            };
        }
    }

    pub fn pending(&self) -> Option<ApprovalRequest> {
        self.slot.lock().ok().and_then(|s| s.pending.clone())
    }

    /// The creator's answer. False when `id` is not the request on screen
    /// (an old dialog answering late changes nothing).
    pub fn decide(&self, id: u64, approve: bool) -> bool {
        let Ok(mut slot) = self.slot.lock() else {
            return false;
        };
        if slot.pending.as_ref().map(|p| p.id) != Some(id) {
            return false;
        }
        slot.answer = Some((id, approve));
        self.changed.notify_all();
        true
    }
}

#[cfg(test)]
mod tests {
    use std::sync::Arc;

    use super::*;

    fn request() -> ApprovalRequest {
        ApprovalRequest {
            id: 0,
            kind: "publish_saved".into(),
            project: "game".into(),
            details: vec!["d".into()],
            reason: "r".into(),
        }
    }

    fn answer_when_shown(
        approvals: Arc<Approvals>,
        approve: bool,
    ) -> std::thread::JoinHandle<bool> {
        std::thread::spawn(move || {
            loop {
                if let Some(pending) = approvals.pending() {
                    return approvals.decide(pending.id, approve);
                }
                std::thread::sleep(Duration::from_millis(5));
            }
        })
    }

    #[test]
    fn the_screen_decides() {
        let approvals = Arc::new(Approvals::default());
        let clicker = answer_when_shown(approvals.clone(), true);
        assert_eq!(
            approvals.request(request(), Duration::from_secs(5)),
            Decision::Approved
        );
        assert!(clicker.join().unwrap());
        assert!(approvals.pending().is_none());

        let clicker = answer_when_shown(approvals.clone(), false);
        assert_eq!(
            approvals.request(request(), Duration::from_secs(5)),
            Decision::Declined
        );
        assert!(clicker.join().unwrap());
    }

    #[test]
    fn no_answer_times_out_and_late_answers_change_nothing() {
        let approvals = Approvals::default();
        assert_eq!(
            approvals.request(request(), Duration::from_millis(30)),
            Decision::TimedOut
        );
        assert!(approvals.pending().is_none());
        assert!(!approvals.decide(1, true), "the request is gone");
        assert!(!approvals.decide(99, true));
    }
}
