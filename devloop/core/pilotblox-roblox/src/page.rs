//! Game page images through Open Cloud: the icon and the gallery thumbnails
//! (the part of `scripts/game-page.ps1` that needs no account cookie).
//!
//! Each image is uploaded as an Open Use image asset (the place update
//! refuses any other kind), then the start place's `icon` or `previews`
//! field is set. Uploads and updates answer with an operation to poll.
//! Changing the page is visible to players, so it needs a
//! [`PageConfirmation`] for that place.

use std::path::Path;
use std::time::Duration;

use serde::Serialize;
use serde_json::{Value, json};

use crate::http::{
    Body, HttpError, Method, Part, Request, Response, Transport, error_message, multipart,
};
use crate::vault::OpenCloudKey;

const ASSETS: &str = "https://apis.roblox.com/assets/v1";

/// Largest image accepted before sending (Roblox's own limit is larger).
pub const MAX_IMAGE_BYTES: usize = 20 * 1024 * 1024;

/// The creator agreed to change this place's page images.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct PageConfirmation {
    place_id: u64,
}

impl PageConfirmation {
    pub fn confirmed_for(place_id: u64) -> Self {
        Self { place_id }
    }
}

/// A thumbnail file and the text a screen reader says for it.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Thumbnail<'a> {
    pub file: &'a Path,
    pub alt_text: &'a str,
}

/// Who owns the experience; uploaded images belong to the same owner.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
pub enum Owner {
    User(u64),
    Group(u64),
}

/// How often and how long to poll operations.
#[derive(Debug, Clone, Copy)]
pub struct Polling {
    pub interval: Duration,
    pub attempts: usize,
}

impl Default for Polling {
    fn default() -> Self {
        Self {
            interval: Duration::from_secs(2),
            attempts: 40,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum PageError {
    #[error("the page confirmation was for another place")]
    ConfirmationMismatch,
    #[error("{0}: images must be PNG or JPEG files")]
    NotAnImage(String),
    #[error("{0}: the image is larger than 20 MB")]
    TooLarge(String),
    #[error("could not read {0}")]
    ReadFile(String),
    #[error("Roblox does not recognise the API key; paste it again")]
    KeyRejected,
    #[error(
        "the API key cannot change this game's images. In the Creator Hub, add this experience to the key with \"asset\" read and write. (Roblox said: {0})"
    )]
    NotAllowed(String),
    #[error("Roblox did not find this experience or place; check that the key covers it")]
    NotFound,
    #[error(
        "Roblox is busy or failing (HTTP {status}); try again in a few minutes. (Roblox said: {message})"
    )]
    Unavailable { status: u16, message: String },
    #[error("Roblox refused {what} (HTTP {status}): {message}")]
    Refused {
        what: String,
        status: u16,
        message: String,
    },
    #[error(
        "Roblox did not finish {0} in time; it may still finish, check the page in a few minutes"
    )]
    Timeout(String),
    #[error("Roblox could not {what}: {detail}")]
    OperationFailed { what: String, detail: String },
    #[error("Roblox's answer could not be read")]
    BadAnswer,
    #[error(transparent)]
    Http(#[from] HttpError),
}

fn fail(response: &Response, what: &str) -> PageError {
    let message = error_message(&response.body);
    match response.status {
        401 => PageError::KeyRejected,
        403 => PageError::NotAllowed(message),
        404 => PageError::NotFound,
        429 | 500..=599 => PageError::Unavailable {
            status: response.status,
            message,
        },
        status => PageError::Refused {
            what: what.to_owned(),
            status,
            message,
        },
    }
}

fn parse(response: &Response, what: &str) -> Result<Value, PageError> {
    if !(200..300).contains(&response.status) {
        return Err(fail(response, what));
    }
    serde_json::from_str(&response.body).map_err(|_| PageError::BadAnswer)
}

/// PNG or JPEG, judged by the file's first bytes, not its name.
fn image_type(data: &[u8]) -> Option<&'static str> {
    if data.starts_with(b"\x89PNG\r\n\x1a\n") {
        Some("image/png")
    } else if data.starts_with(&[0xFF, 0xD8, 0xFF]) {
        Some("image/jpeg")
    } else {
        None
    }
}

struct Client<'a> {
    transport: &'a dyn Transport,
    key: &'a OpenCloudKey,
    sleep: &'a dyn Fn(Duration),
    polling: Polling,
}

impl Client<'_> {
    fn send(&self, method: Method, url: &str, body: Body<'_>) -> Result<Response, PageError> {
        Ok(self.transport.send(&Request {
            bearer: None,
            method,
            url,
            api_key: Some(self.key.expose()),
            body,
        })?)
    }

    /// Polls an operation (`{path, done, response, error, metadata}`) until done.
    fn wait(&self, mut operation: Value, what: &str) -> Result<Value, PageError> {
        let path = operation
            .get("path")
            .and_then(Value::as_str)
            .map(str::to_owned);
        for _ in 0..self.polling.attempts {
            if operation.get("done").and_then(Value::as_bool) == Some(true) {
                break;
            }
            let Some(path) = &path else { break };
            (self.sleep)(self.polling.interval);
            operation = parse(
                &self.send(Method::Get, &format!("{ASSETS}/{path}"), Body::Empty)?,
                what,
            )?;
        }
        if let Some(error) = operation.get("error").filter(|e| !e.is_null()) {
            let detail = operation
                .get("metadata")
                .filter(|m| !m.is_null())
                .unwrap_or(error)
                .to_string()
                .chars()
                .take(300)
                .collect();
            return Err(PageError::OperationFailed {
                what: what.to_owned(),
                detail,
            });
        }
        if path.is_some() && operation.get("done").and_then(Value::as_bool) != Some(true) {
            return Err(PageError::Timeout(what.to_owned()));
        }
        Ok(operation)
    }

    fn owner(&self, universe_id: u64) -> Result<Owner, PageError> {
        let info = parse(
            &self.send(
                Method::Get,
                &format!("https://apis.roblox.com/cloud/v2/universes/{universe_id}"),
                Body::Empty,
            )?,
            "the experience",
        )?;
        let id = |field: &str, prefix: &str| {
            info.get(field)?
                .as_str()?
                .strip_prefix(prefix)?
                .parse::<u64>()
                .ok()
        };
        id("user", "users/")
            .map(Owner::User)
            .or_else(|| id("group", "groups/").map(Owner::Group))
            .ok_or(PageError::BadAnswer)
    }

    /// Uploads one image as an Open Use asset and returns its asset id.
    fn upload(&self, owner: Owner, file: &Path, display_name: &str) -> Result<u64, PageError> {
        let shown = file
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_default();
        let data = std::fs::read(file).map_err(|_| PageError::ReadFile(shown.clone()))?;
        let content_type = image_type(&data).ok_or_else(|| PageError::NotAnImage(shown.clone()))?;
        if data.len() > MAX_IMAGE_BYTES {
            return Err(PageError::TooLarge(shown));
        }
        let creator = match owner {
            Owner::User(id) => json!({ "userId": id.to_string() }),
            Owner::Group(id) => json!({ "groupId": id.to_string() }),
        };
        let request = json!({
            "assetType": "Image",
            "displayName": display_name,
            "description": display_name,
            "creationContext": { "creator": creator, "assetPrivacy": "OpenUse" },
        })
        .to_string();
        let (content_type, body) = multipart(&[
            Part {
                name: "request",
                filename: None,
                content_type: Some("application/json"),
                data: request.as_bytes(),
            },
            Part {
                name: "fileContent",
                filename: Some(&shown),
                content_type: Some(content_type),
                data: &data,
            },
        ]);
        let what = format!("the upload of {shown}");
        let response = self.send(
            Method::Post,
            &format!("{ASSETS}/assets"),
            Body::Bytes {
                content_type: &content_type,
                data: &body,
            },
        )?;
        let operation = self.wait(parse(&response, &what)?, &what)?;
        let id = operation.pointer("/response/assetId");
        id.and_then(|v| {
            v.as_str()
                .and_then(|s| s.parse().ok())
                .or_else(|| v.as_u64())
        })
        .ok_or(PageError::BadAnswer)
    }

    /// Sets one field of the place asset (`icon` or `previews`).
    fn update_place(
        &self,
        place_id: u64,
        mask: &str,
        fields: Value,
        what: &str,
    ) -> Result<(), PageError> {
        let mut request = json!({ "assetId": place_id.to_string() });
        if let (Some(target), Some(source)) = (request.as_object_mut(), fields.as_object()) {
            target.extend(source.clone());
        }
        let request = request.to_string();
        let (content_type, body) = multipart(&[Part {
            name: "request",
            filename: None,
            content_type: Some("application/json"),
            data: request.as_bytes(),
        }]);
        let url = format!("{ASSETS}/assets/{place_id}?updateMask={mask}");
        let response = self.send(
            Method::Patch,
            &url,
            Body::Bytes {
                content_type: &content_type,
                data: &body,
            },
        )?;
        self.wait(parse(&response, what)?, what)?;
        Ok(())
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct PageImages {
    pub icon: Option<u64>,
    pub thumbnails: Vec<u64>,
}

/// Uploads and sets the icon and/or thumbnails of the place's page.
/// `None` / empty leaves that part as it is.
#[allow(clippy::too_many_arguments)]
pub fn set_page_images(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    universe_id: u64,
    place_id: u64,
    confirmation: PageConfirmation,
    icon: Option<&Path>,
    thumbnails: &[Thumbnail<'_>],
    polling: Polling,
    sleep: &dyn Fn(Duration),
) -> Result<PageImages, PageError> {
    if confirmation.place_id != place_id {
        return Err(PageError::ConfirmationMismatch);
    }
    // Check every file before uploading anything.
    for file in icon.into_iter().chain(thumbnails.iter().map(|t| t.file)) {
        let shown = file
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_default();
        let mut head = [0u8; 8];
        let read =
            std::fs::File::open(file).and_then(|mut f| std::io::Read::read(&mut f, &mut head));
        match read {
            Ok(n) if image_type(&head[..n]).is_some() => {}
            Ok(_) => return Err(PageError::NotAnImage(shown)),
            Err(_) => return Err(PageError::ReadFile(shown)),
        }
    }

    let client = Client {
        transport,
        key,
        sleep,
        polling,
    };
    let owner = client.owner(universe_id)?;
    let mut done = PageImages {
        icon: None,
        thumbnails: Vec::new(),
    };

    if let Some(icon) = icon {
        let id = client.upload(owner, icon, "Game icon")?;
        client.update_place(
            place_id,
            "icon",
            json!({ "icon": format!("assets/{id}") }),
            "set the icon",
        )?;
        done.icon = Some(id);
    }
    if !thumbnails.is_empty() {
        let mut previews = Vec::new();
        for (index, thumbnail) in thumbnails.iter().enumerate() {
            let id = client.upload(
                owner,
                thumbnail.file,
                &format!("Game thumbnail {}", index + 1),
            )?;
            previews
                .push(json!({ "asset": format!("assets/{id}"), "altText": thumbnail.alt_text }));
            done.thumbnails.push(id);
        }
        client.update_place(
            place_id,
            "previews",
            json!({ "previews": previews }),
            "set the thumbnails",
        )?;
    }
    Ok(done)
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use super::*;

    const PNG: &[u8] = b"\x89PNG\r\n\x1a\nrest-of-image";

    type Seen = (Method, String, String);

    struct Script {
        answers: RefCell<Vec<(u16, String)>>,
        seen: RefCell<Vec<Seen>>,
    }

    impl Transport for Script {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            let body = match &request.body {
                Body::Bytes { data, .. } => String::from_utf8_lossy(data).into_owned(),
                _ => String::new(),
            };
            self.seen
                .borrow_mut()
                .push((request.method, request.url.to_owned(), body));
            let mut answers = self.answers.borrow_mut();
            assert!(!answers.is_empty(), "unexpected request to {}", request.url);
            let (status, body) = answers.remove(0);
            Ok(Response { status, body })
        }
    }

    fn script(answers: &[(u16, &str)]) -> Script {
        Script {
            answers: RefCell::new(answers.iter().map(|(s, b)| (*s, (*b).to_owned())).collect()),
            seen: RefCell::new(Vec::new()),
        }
    }

    fn key() -> OpenCloudKey {
        OpenCloudKey::parse("page-test-key-0123456789").unwrap()
    }

    fn files() -> (tempfile::TempDir, std::path::PathBuf, std::path::PathBuf) {
        let dir = tempfile::TempDir::new().unwrap();
        let icon = dir.path().join("icon.png");
        let thumb = dir.path().join("thumb.png");
        std::fs::write(&icon, PNG).unwrap();
        std::fs::write(&thumb, PNG).unwrap();
        (dir, icon, thumb)
    }

    const UNIVERSE: &str = r#"{"path":"universes/10","user":"users/77"}"#;
    const POLLING: Polling = Polling {
        interval: Duration::ZERO,
        attempts: 5,
    };

    #[test]
    fn sets_icon_and_thumbnails_waiting_for_operations() {
        let (_dir, icon, thumb) = files();
        let roblox = script(&[
            (200, UNIVERSE),
            (200, r#"{"path":"operations/up1","done":false}"#),
            (
                200,
                r#"{"path":"operations/up1","done":true,"response":{"assetId":"501"}}"#,
            ),
            (200, r#"{"path":"operations/icon","done":true}"#),
            (
                200,
                r#"{"path":"operations/up2","done":true,"response":{"assetId":"502"}}"#,
            ),
            (200, r#"{"path":"operations/prev","done":true}"#),
        ]);
        let thumbnails = [Thumbnail {
            file: &thumb,
            alt_text: "A fish jumping",
        }];
        let done = set_page_images(
            &roblox,
            &key(),
            10,
            20,
            PageConfirmation::confirmed_for(20),
            Some(&icon),
            &thumbnails,
            POLLING,
            &|_| {},
        )
        .unwrap();
        assert_eq!(
            done,
            PageImages {
                icon: Some(501),
                thumbnails: vec![502]
            }
        );

        let seen = roblox.seen.borrow();
        assert_eq!(seen[0].1, "https://apis.roblox.com/cloud/v2/universes/10");
        assert_eq!(
            (seen[1].0, seen[1].1.as_str()),
            (Method::Post, "https://apis.roblox.com/assets/v1/assets")
        );
        assert!(
            seen[1].2.contains(r#""assetPrivacy":"OpenUse""#)
                && seen[1].2.contains(r#""userId":"77""#),
            "{}",
            seen[1].2
        );
        assert!(
            seen[1]
                .2
                .contains("name=\"fileContent\"; filename=\"icon.png\"\r\nContent-Type: image/png")
        );
        assert_eq!(
            seen[2].1,
            "https://apis.roblox.com/assets/v1/operations/up1"
        );
        assert_eq!(
            (seen[3].0, seen[3].1.as_str()),
            (
                Method::Patch,
                "https://apis.roblox.com/assets/v1/assets/20?updateMask=icon"
            )
        );
        assert!(
            seen[3].2.contains(r#""icon":"assets/501""#) && seen[3].2.contains(r#""assetId":"20""#)
        );
        assert!(seen[5].1.ends_with("?updateMask=previews"));
        // Key order inside the JSON depends on serde_json features, so look for each field.
        let previews = &seen[5].2;
        assert!(previews.contains(r#""previews":[{"#), "{previews}");
        assert!(
            previews.contains(r#""altText":"A fish jumping""#),
            "{previews}"
        );
        assert!(previews.contains(r#""asset":"assets/502""#), "{previews}");
    }

    #[test]
    fn nothing_is_sent_without_confirmation_or_with_bad_files() {
        let (dir, icon, _) = files();
        let roblox = script(&[]);
        let wrong = PageConfirmation::confirmed_for(99);
        assert_eq!(
            set_page_images(
                &roblox,
                &key(),
                10,
                20,
                wrong,
                Some(&icon),
                &[],
                POLLING,
                &|_| {}
            )
            .err(),
            Some(PageError::ConfirmationMismatch)
        );

        let text = dir.path().join("icon.png.txt");
        std::fs::write(&text, "not an image").unwrap();
        let ok = PageConfirmation::confirmed_for(20);
        let bad = [Thumbnail {
            file: &text,
            alt_text: "",
        }];
        assert!(matches!(
            set_page_images(
                &roblox,
                &key(),
                10,
                20,
                ok,
                Some(&icon),
                &bad,
                POLLING,
                &|_| {}
            ),
            Err(PageError::NotAnImage(_))
        ));
        assert!(
            roblox.seen.borrow().is_empty(),
            "a bad file stops everything before the first upload"
        );
    }

    #[test]
    fn group_games_and_operation_failures() {
        let (_dir, icon, _) = files();
        let roblox = script(&[
            (200, r#"{"group":"groups/5"}"#),
            (
                200,
                r#"{"path":"operations/up","done":true,"response":{"assetId":"9"}}"#,
            ),
            (
                200,
                r#"{"path":"operations/icon","done":true,"error":{"code":3},"metadata":{"reason":"must be open use"}}"#,
            ),
        ]);
        let error = set_page_images(
            &roblox,
            &key(),
            10,
            20,
            PageConfirmation::confirmed_for(20),
            Some(&icon),
            &[],
            POLLING,
            &|_| {},
        )
        .unwrap_err();
        assert!(roblox.seen.borrow()[1].2.contains(r#""groupId":"5""#));
        match error {
            PageError::OperationFailed { what, detail } => {
                assert_eq!(what, "set the icon");
                assert!(detail.contains("must be open use"));
            }
            other => panic!("{other:?}"),
        }
    }

    #[test]
    fn slow_operations_time_out_and_errors_explain() {
        let (_dir, icon, _) = files();
        let pending = r#"{"path":"operations/up","done":false}"#;
        let mut answers = vec![(200, UNIVERSE), (200, pending)];
        answers.extend(std::iter::repeat_n((200, pending), 5));
        let roblox = script(&answers);
        let error = set_page_images(
            &roblox,
            &key(),
            10,
            20,
            PageConfirmation::confirmed_for(20),
            Some(&icon),
            &[],
            POLLING,
            &|_| {},
        )
        .unwrap_err();
        assert_eq!(
            error,
            PageError::Timeout("the upload of icon.png".to_owned())
        );

        let forbidden = script(&[
            (200, UNIVERSE),
            (403, r#"{"message":"Insufficient scope"}"#),
        ]);
        let error = set_page_images(
            &forbidden,
            &key(),
            10,
            20,
            PageConfirmation::confirmed_for(20),
            Some(&icon),
            &[],
            POLLING,
            &|_| {},
        )
        .unwrap_err();
        assert!(error.to_string().contains("\"asset\" read and write"));
        assert!(!error.to_string().contains("page-test-key"));
    }
}
