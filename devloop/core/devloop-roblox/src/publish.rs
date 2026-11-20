//! Publishing a built place through Open Cloud (port of `scripts/publish.ps1`,
//! which used `rbxcloud experience publish`).
//!
//! A saved version is private; a live version reaches players, so it needs
//! a [`LiveConfirmation`] that only the confirmation screen creates.

use std::path::Path;
use std::time::Duration;

use serde::Serialize;

use crate::http::{Body, HttpError, Method, Request, Transport, error_message};
use crate::vault::OpenCloudKey;

/// Waits between attempts after a transient answer (409 busy, 429, 5xx).
pub const RETRY_WAITS: [Duration; 3] = [
    Duration::from_secs(15),
    Duration::from_secs(45),
    Duration::from_secs(90),
];

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
pub struct PlaceTarget {
    pub universe_id: u64,
    pub place_id: u64,
}

/// Proof that the creator confirmed going live for this exact place.
/// Created by the confirmation screen after the creator clicks "Publish live".
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LiveConfirmation {
    place_id: u64,
}

impl LiveConfirmation {
    pub fn confirmed_for(place_id: u64) -> Self {
        Self { place_id }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PublishMode {
    Saved,
    Live(LiveConfirmation),
}

impl PublishMode {
    fn version_type(self) -> &'static str {
        match self {
            PublishMode::Saved => "Saved",
            PublishMode::Live(_) => "Published",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Published {
    pub version_number: u64,
    pub live: bool,
    pub attempts: usize,
}

#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum PublishError {
    #[error("the live confirmation was for another place")]
    ConfirmationMismatch,
    #[error("the place file must be .rbxl or .rbxlx")]
    UnknownFileType,
    #[error("could not read the place file: {0}")]
    ReadFile(String),
    #[error(
        "the API key does not allow publishing this game. In the Creator Hub, add this experience to the key with \"universe-places\" write. (Roblox said: {0})"
    )]
    NotAllowed(String),
    #[error("Roblox does not recognise the API key; paste it again")]
    KeyRejected,
    #[error(
        "Roblox did not find this experience or place; check the ids, and that the key covers this experience"
    )]
    NotFound,
    #[error(
        "Roblox keeps answering that the place is busy. This usually means the place is open in Roblox Studio: close it there and publish again. (Roblox said: {0})"
    )]
    Busy(String),
    #[error(
        "Roblox is overloaded or failing (HTTP {status}); try again in a few minutes. (Roblox said: {message})"
    )]
    Unavailable { status: u16, message: String },
    #[error("Roblox refused the place file (HTTP {status}): {message}")]
    Refused { status: u16, message: String },
    #[error(transparent)]
    Http(#[from] HttpError),
}

/// Content type Open Cloud expects for a place file.
fn content_type(file: &Path) -> Result<&'static str, PublishError> {
    match file
        .extension()
        .and_then(|e| e.to_str())
        .map(str::to_ascii_lowercase)
        .as_deref()
    {
        Some("rbxl") => Ok("application/octet-stream"),
        Some("rbxlx") => Ok("application/xml"),
        _ => Err(PublishError::UnknownFileType),
    }
}

pub fn publish_url(target: PlaceTarget, mode: PublishMode) -> String {
    format!(
        "https://apis.roblox.com/universes/v1/{}/places/{}/versions?versionType={}",
        target.universe_id,
        target.place_id,
        mode.version_type()
    )
}

/// Publishes `file` to `target`, retrying transient answers after the waits
/// in `waits` (`sleep` does the waiting, so tests do not wait).
pub fn publish_place(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    target: PlaceTarget,
    mode: PublishMode,
    file: &Path,
    waits: &[Duration],
    sleep: &dyn Fn(Duration),
) -> Result<Published, PublishError> {
    if let PublishMode::Live(confirmation) = mode
        && confirmation.place_id != target.place_id
    {
        return Err(PublishError::ConfirmationMismatch);
    }
    let content_type = content_type(file)?;
    let data = std::fs::read(file).map_err(|e| PublishError::ReadFile(e.kind().to_string()))?;
    let url = publish_url(target, mode);

    let mut attempt = 0;
    loop {
        attempt += 1;
        let response = transport.send(&Request {
            bearer: None,
            method: Method::Post,
            url: &url,
            api_key: Some(key.expose()),
            body: Body::Bytes {
                content_type,
                data: &data,
            },
        })?;
        let message = || error_message(&response.body);
        let failure = match response.status {
            200..=299 => {
                let value: serde_json::Value =
                    serde_json::from_str(&response.body).unwrap_or_default();
                let version_number = value
                    .get("versionNumber")
                    .and_then(serde_json::Value::as_u64)
                    .unwrap_or_default();
                return Ok(Published {
                    version_number,
                    live: matches!(mode, PublishMode::Live(_)),
                    attempts: attempt,
                });
            }
            401 => return Err(PublishError::KeyRejected),
            403 => return Err(PublishError::NotAllowed(message())),
            404 => return Err(PublishError::NotFound),
            409 => PublishError::Busy(message()),
            429 | 500..=599 => PublishError::Unavailable {
                status: response.status,
                message: message(),
            },
            status => {
                return Err(PublishError::Refused {
                    status,
                    message: message(),
                });
            }
        };
        match waits.get(attempt - 1) {
            Some(wait) => sleep(*wait),
            None => return Err(failure),
        }
    }
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use super::*;
    use crate::http::Response;

    /// URL, API key, content type and body size of one request.
    type Seen = (String, Option<String>, String, usize);
    /// Status, body and the check the resulting error must pass.
    type Case = (u16, &'static str, fn(&PublishError) -> bool);

    struct Script {
        answers: RefCell<Vec<(u16, &'static str)>>,
        seen: RefCell<Vec<Seen>>,
    }

    impl Transport for Script {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            let (content_type, size) = match &request.body {
                Body::Bytes { content_type, data } => ((*content_type).to_owned(), data.len()),
                _ => (String::new(), 0),
            };
            self.seen.borrow_mut().push((
                request.url.to_owned(),
                request.api_key.map(str::to_owned),
                content_type,
                size,
            ));
            let (status, body) = self.answers.borrow_mut().remove(0);
            Ok(Response {
                status,
                body: body.to_owned(),
            })
        }
    }

    fn script(answers: &[(u16, &'static str)]) -> Script {
        Script {
            answers: RefCell::new(answers.to_vec()),
            seen: RefCell::new(Vec::new()),
        }
    }

    const TARGET: PlaceTarget = PlaceTarget {
        universe_id: 111,
        place_id: 222,
    };

    fn place() -> (tempfile::TempDir, std::path::PathBuf) {
        let dir = tempfile::TempDir::new().unwrap();
        let file = dir.path().join("game.rbxl");
        std::fs::write(&file, [1u8, 2, 3, 4]).unwrap();
        (dir, file)
    }

    fn key() -> OpenCloudKey {
        OpenCloudKey::parse("publish-test-key-0123456789").unwrap()
    }

    #[test]
    fn saved_publish_sends_the_file_and_reads_the_version() {
        let (_dir, file) = place();
        let roblox = script(&[(200, r#"{"versionNumber": 42}"#)]);
        let done = publish_place(
            &roblox,
            &key(),
            TARGET,
            PublishMode::Saved,
            &file,
            &RETRY_WAITS,
            &|_| {},
        )
        .unwrap();
        assert_eq!(
            done,
            Published {
                version_number: 42,
                live: false,
                attempts: 1
            }
        );
        let seen = roblox.seen.borrow();
        assert_eq!(
            seen[0].0,
            "https://apis.roblox.com/universes/v1/111/places/222/versions?versionType=Saved"
        );
        assert_eq!(seen[0].1.as_deref(), Some("publish-test-key-0123456789"));
        assert_eq!(
            (seen[0].2.as_str(), seen[0].3),
            ("application/octet-stream", 4)
        );
    }

    #[test]
    fn live_needs_a_confirmation_for_the_same_place() {
        let (_dir, file) = place();
        let wrong = PublishMode::Live(LiveConfirmation::confirmed_for(999));
        let roblox = script(&[]);
        assert_eq!(
            publish_place(&roblox, &key(), TARGET, wrong, &file, &[], &|_| {}).err(),
            Some(PublishError::ConfirmationMismatch)
        );
        assert!(
            roblox.seen.borrow().is_empty(),
            "nothing sent without the right confirmation"
        );

        let roblox = script(&[(200, r#"{"versionNumber": 7}"#)]);
        let live = PublishMode::Live(LiveConfirmation::confirmed_for(222));
        assert!(
            publish_place(&roblox, &key(), TARGET, live, &file, &[], &|_| {})
                .unwrap()
                .live
        );
        assert!(roblox.seen.borrow()[0].0.ends_with("versionType=Published"));
    }

    #[test]
    fn transient_answers_are_retried_then_explained() {
        let (_dir, file) = place();
        let waited = RefCell::new(Vec::new());
        let sleep = |d: Duration| waited.borrow_mut().push(d);

        let roblox = script(&[(503, "{}"), (429, "{}"), (200, r#"{"versionNumber": 3}"#)]);
        let done = publish_place(
            &roblox,
            &key(),
            TARGET,
            PublishMode::Saved,
            &file,
            &RETRY_WAITS,
            &sleep,
        )
        .unwrap();
        assert_eq!(done.attempts, 3);
        assert_eq!(*waited.borrow(), RETRY_WAITS[..2]);

        let busy = r#"{"errors":[{"message":"Save failed. Server is busy"}]}"#;
        let roblox = script(&[(409, busy), (409, busy), (409, busy), (409, busy)]);
        match publish_place(
            &roblox,
            &key(),
            TARGET,
            PublishMode::Saved,
            &file,
            &RETRY_WAITS,
            &|_| {},
        ) {
            Err(error @ PublishError::Busy(_)) => {
                assert!(error.to_string().contains("open in Roblox Studio"))
            }
            other => panic!("{other:?}"),
        }
        assert_eq!(roblox.seen.borrow().len(), 4);
    }

    #[test]
    fn permanent_answers_fail_at_once_in_plain_words() {
        let (_dir, file) = place();
        let cases: [Case; 4] = [
            (401, "{}", |e| *e == PublishError::KeyRejected),
            (
                403,
                r#"{"message":"Scope not authorized"}"#,
                |e| matches!(e, PublishError::NotAllowed(m) if m == "Scope not authorized"),
            ),
            (404, "{}", |e| *e == PublishError::NotFound),
            (400, r#"{"message":"Invalid place file"}"#, |e| {
                matches!(e, PublishError::Refused { status: 400, .. })
            }),
        ];
        for (status, body, expected) in cases {
            let roblox = script(&[(status, body)]);
            let error = publish_place(
                &roblox,
                &key(),
                TARGET,
                PublishMode::Saved,
                &file,
                &RETRY_WAITS,
                &|_| panic!("no retry"),
            )
            .unwrap_err();
            assert!(expected(&error), "{status}: {error:?}");
            assert!(!error.to_string().contains("publish-test-key"));
        }
    }

    #[test]
    fn file_type_and_missing_file() {
        let dir = tempfile::TempDir::new().unwrap();
        let roblox = script(&[]);
        let bad = dir.path().join("game.zip");
        assert_eq!(
            publish_place(
                &roblox,
                &key(),
                TARGET,
                PublishMode::Saved,
                &bad,
                &[],
                &|_| {}
            )
            .err(),
            Some(PublishError::UnknownFileType)
        );
        let missing = dir.path().join("missing.rbxlx");
        assert!(matches!(
            publish_place(
                &roblox,
                &key(),
                TARGET,
                PublishMode::Saved,
                &missing,
                &[],
                &|_| {}
            ),
            Err(PublishError::ReadFile(_))
        ));
    }
}
