//! The creator's own Roblox sign-in (decision 14, 2026-11-23): the steps
//! Open Cloud has no endpoint for (creating an experience, the page name,
//! description and translations, going public) done from the app with the
//! session the creator signed in with, in a login window of the app.
//!
//! The session lives only on the creator's machine: in the system vault
//! (see [`crate::vault::Vault::save_roblox_session`]) and in memory while a
//! call runs. It is never sent to PilotBlox's server, written to a file or
//! logged, and errors never carry it. It goes only to `*.roblox.com` over
//! HTTPS, in the `Cookie` header.

use std::cell::RefCell;
use std::fmt;
use std::time::Duration;

use serde::Serialize;
use zeroize::Zeroizing;

use crate::http::{HttpError, Method, error_message};
use crate::kit::PageText;

/// Name of the cookie Roblox keeps the session in.
pub const COOKIE_NAME: &str = ".ROBLOSECURITY";
/// The place Roblox copies for a new experience (the Baseplate template).
const TEMPLATE_PLACE: u64 = 95206881;

#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum SessionError {
    #[error("that is not a Roblox session")]
    Invalid,
    #[error("the Roblox session ended; sign in again")]
    SignedOut,
    #[error("{0}")]
    Network(String),
    #[error("{what} failed ({status}): {message}")]
    Failed {
        what: &'static str,
        status: u16,
        message: String,
    },
    #[error("{0}: unexpected answer from Roblox")]
    Unexpected(&'static str),
}

impl From<HttpError> for SessionError {
    fn from(error: HttpError) -> Self {
        SessionError::Network(error.to_string())
    }
}

pub type Result<T> = std::result::Result<T, SessionError>;

/// The value of the `.ROBLOSECURITY` cookie. Never printed, never serialized,
/// wiped from memory on drop.
pub struct RobloxSession(Zeroizing<String>);

impl RobloxSession {
    /// Checks the shape (trimmed): 50 to 8192 printable ASCII characters
    /// without spaces or `;`, so it cannot add a second cookie or header.
    pub fn parse(text: &str) -> Result<Self> {
        let value = text.trim();
        let ok = value.bytes().all(|b| b.is_ascii_graphic() && b != b';');
        if !(50..=8192).contains(&value.len()) || !ok {
            return Err(SessionError::Invalid);
        }
        Ok(Self(Zeroizing::new(value.to_owned())))
    }

    /// The value, only for the `Cookie` header of a call to roblox.com.
    pub fn expose(&self) -> &str {
        &self.0
    }
}

impl fmt::Debug for RobloxSession {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("RobloxSession(hidden)")
    }
}

pub struct WebRequest<'a> {
    pub method: Method,
    pub url: &'a str,
    pub json: Option<String>,
    /// A multipart form (name, value) instead of JSON (game passes take one).
    pub form: Option<Vec<(String, String)>>,
}

/// A `multipart/form-data` body of text fields with `boundary`.
pub fn multipart(fields: &[(String, String)], boundary: &str) -> String {
    let mut body = String::new();
    for (name, value) in fields {
        body.push_str(&format!(
            "--{boundary}\r\nContent-Disposition: form-data; name=\"{name}\"\r\n\r\n{value}\r\n"
        ));
    }
    body.push_str(&format!("--{boundary}--\r\n"));
    body
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct WebResponse {
    pub status: u16,
    pub body: String,
    /// The `x-csrf-token` header Roblox sends with a 403 to a write.
    pub csrf: Option<String>,
}

/// Calls to roblox.com with the session cookie. Behind a trait so tests run
/// without network.
pub trait WebTransport {
    fn send(
        &self,
        request: &WebRequest<'_>,
        session: &RobloxSession,
        csrf: Option<&str>,
    ) -> std::result::Result<WebResponse, HttpError>;
}

/// Only Roblox's own HTTPS hosts ever get the cookie.
pub fn roblox_url(url: &str) -> bool {
    let Some(rest) = url.strip_prefix("https://") else {
        return false;
    };
    let host = rest.split(['/', '?', '#']).next().unwrap_or("");
    host == "roblox.com" || host.ends_with(".roblox.com")
}

/// The real transport (`ureq`, rustls).
pub struct UreqWebTransport {
    agent: ureq::Agent,
}

impl UreqWebTransport {
    pub fn new() -> Self {
        let config = ureq::Agent::config_builder()
            .http_status_as_error(false)
            .timeout_global(Some(Duration::from_secs(60)))
            // Never follow a redirect: the cookie must not leave roblox.com.
            .max_redirects(0)
            .user_agent(concat!("PilotBlox/", env!("CARGO_PKG_VERSION")))
            .build();
        Self {
            agent: config.into(),
        }
    }
}

impl Default for UreqWebTransport {
    fn default() -> Self {
        Self::new()
    }
}

impl WebTransport for UreqWebTransport {
    fn send(
        &self,
        request: &WebRequest<'_>,
        session: &RobloxSession,
        csrf: Option<&str>,
    ) -> std::result::Result<WebResponse, HttpError> {
        if !roblox_url(request.url) {
            return Err(HttpError::Network("not a roblox.com address".to_owned()));
        }
        // Error text from ureq names the host and the failure, never headers.
        let network = |error: ureq::Error| HttpError::Network(error.to_string());
        let cookie = format!("{COOKIE_NAME}={}", session.expose());
        let cookie = Zeroizing::new(cookie);
        let result = match request.method {
            Method::Get | Method::Delete => {
                let builder = if request.method == Method::Get {
                    self.agent.get(request.url)
                } else {
                    self.agent.delete(request.url)
                };
                let mut builder = builder.header("cookie", cookie.as_str());
                if let Some(token) = csrf {
                    builder = builder.header("x-csrf-token", token);
                }
                builder.call()
            }
            Method::Post | Method::Patch => {
                let builder = if request.method == Method::Post {
                    self.agent.post(request.url)
                } else {
                    self.agent.patch(request.url)
                };
                let boundary = format!(
                    "PilotBlox{:x}",
                    std::time::SystemTime::now()
                        .duration_since(std::time::UNIX_EPOCH)
                        .map(|d| d.as_nanos())
                        .unwrap_or(0)
                );
                let (content_type, body) = match &request.form {
                    Some(fields) => (
                        format!("multipart/form-data; boundary={boundary}"),
                        multipart(fields, &boundary),
                    ),
                    None => (
                        "application/json".to_owned(),
                        request.json.clone().unwrap_or_default(),
                    ),
                };
                let mut builder = builder
                    .header("cookie", cookie.as_str())
                    .header("content-type", content_type.as_str());
                if let Some(token) = csrf {
                    builder = builder.header("x-csrf-token", token);
                }
                builder.send(body.as_bytes())
            }
        };
        let mut response = result.map_err(network)?;
        let status = response.status().as_u16();
        let csrf = response
            .headers()
            .get("x-csrf-token")
            .and_then(|v| v.to_str().ok())
            .map(str::to_owned);
        let body = response.body_mut().read_to_string().map_err(network)?;
        Ok(WebResponse { status, body, csrf })
    }
}

/// One signed-in conversation with roblox.com: keeps the CSRF token Roblox
/// hands out on the first write.
pub struct Web<'a> {
    transport: &'a dyn WebTransport,
    session: &'a RobloxSession,
    csrf: RefCell<Option<String>>,
}

impl<'a> Web<'a> {
    pub fn new(transport: &'a dyn WebTransport, session: &'a RobloxSession) -> Self {
        Self {
            transport,
            session,
            csrf: RefCell::new(None),
        }
    }

    fn call(
        &self,
        what: &'static str,
        method: Method,
        url: &str,
        json: Option<serde_json::Value>,
    ) -> Result<serde_json::Value> {
        self.send(
            what,
            WebRequest {
                method,
                url,
                json: json.map(|v| v.to_string()),
                form: None,
            },
        )
    }

    /// A multipart form post (game passes).
    pub(crate) fn call_form(
        &self,
        what: &'static str,
        method: Method,
        url: &str,
        fields: Vec<(String, String)>,
    ) -> Result<serde_json::Value> {
        self.send(
            what,
            WebRequest {
                method,
                url,
                json: None,
                form: Some(fields),
            },
        )
    }

    pub(crate) fn call_json(
        &self,
        what: &'static str,
        method: Method,
        url: &str,
        json: serde_json::Value,
    ) -> Result<serde_json::Value> {
        self.call(what, method, url, Some(json))
    }

    pub(crate) fn get(&self, what: &'static str, url: &str) -> Result<serde_json::Value> {
        self.call(what, Method::Get, url, None)
    }

    fn send(&self, what: &'static str, request: WebRequest<'_>) -> Result<serde_json::Value> {
        for attempt in 0..2 {
            let token = self.csrf.borrow().clone();
            let response = self
                .transport
                .send(&request, self.session, token.as_deref())?;
            if response.status == 403
                && attempt == 0
                && let Some(fresh) = response.csrf
            {
                *self.csrf.borrow_mut() = Some(fresh);
                continue;
            }
            if response.status == 401 {
                return Err(SessionError::SignedOut);
            }
            if !(200..300).contains(&response.status) {
                return Err(SessionError::Failed {
                    what,
                    status: response.status,
                    message: error_message(&response.body),
                });
            }
            let body = response.body.trim();
            if body.is_empty() {
                return Ok(serde_json::Value::Null);
            }
            return serde_json::from_str(body).map_err(|_| SessionError::Unexpected(what));
        }
        Err(SessionError::Unexpected(what))
    }
}

/// Who is signed in.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct RobloxAccount {
    pub id: u64,
    pub name: String,
    pub display_name: String,
}

pub fn who(web: &Web<'_>) -> Result<RobloxAccount> {
    let value = web.call(
        "Read the account",
        Method::Get,
        "https://users.roblox.com/v1/users/authenticated",
        None,
    )?;
    let id = value.get("id").and_then(|v| v.as_u64());
    let name = value.get("name").and_then(|v| v.as_str());
    match (id, name) {
        (Some(id), Some(name)) => Ok(RobloxAccount {
            id,
            name: name.to_owned(),
            display_name: value
                .get("displayName")
                .and_then(|v| v.as_str())
                .unwrap_or(name)
                .to_owned(),
        }),
        _ => Err(SessionError::Unexpected("Read the account")),
    }
}

/// Ends the session on Roblox too, so a copy of it stops working.
pub fn sign_out(web: &Web<'_>) -> Result<()> {
    web.call(
        "Sign out",
        Method::Post,
        "https://auth.roblox.com/v2/logout",
        None,
    )
    .map(|_| ())
}

/// A new private experience, made from Roblox's Baseplate template like the
/// Creator Hub's "Create Experience" button, then named.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct NewExperience {
    pub universe_id: u64,
    pub place_id: u64,
}

pub fn create_experience(web: &Web<'_>, name: &str) -> Result<NewExperience> {
    let name = name.trim();
    if name.is_empty() || name.chars().count() > crate::kit::NAME_LIMIT {
        return Err(SessionError::Failed {
            what: "Create the experience",
            status: 0,
            message: format!(
                "the name must have 1 to {} characters",
                crate::kit::NAME_LIMIT
            ),
        });
    }
    let created = web.call(
        "Create the experience",
        Method::Post,
        "https://apis.roblox.com/universes/v1/universes/create",
        Some(serde_json::json!({ "templatePlaceId": TEMPLATE_PLACE })),
    )?;
    let universe_id = created.get("universeId").and_then(|v| v.as_u64());
    let place_id = created.get("rootPlaceId").and_then(|v| v.as_u64());
    let (Some(universe_id), Some(place_id)) = (universe_id, place_id) else {
        return Err(SessionError::Unexpected("Create the experience"));
    };
    web.call(
        "Name the experience",
        Method::Patch,
        &format!("https://develop.roblox.com/v2/universes/{universe_id}/configuration"),
        Some(serde_json::json!({ "name": name })),
    )?;
    // A new experience can save in Studio's play tests too (best effort: the
    // experience is made either way, and the Test step can turn it on later).
    let _ = allow_studio_api_access(
        web,
        universe_id,
        WebConfirmation::confirmed_for(universe_id),
    );
    Ok(NewExperience {
        universe_id,
        place_id,
    })
}

/// Sets how many players one server of the place holds (the start place's
/// "Server size" on the Creator Hub). Roblox answers with the place's
/// settings: they must show the new size.
pub fn set_server_size(
    web: &Web<'_>,
    universe_id: u64,
    place_id: u64,
    size: u32,
    confirmation: WebConfirmation,
) -> Result<()> {
    check(confirmation, universe_id)?;
    if !(1..=700).contains(&size) {
        return Err(SessionError::Failed {
            what: "Set the server size",
            status: 0,
            message: "the server size must be 1 to 700 players".to_owned(),
        });
    }
    let answer = web.call(
        "Set the server size",
        Method::Patch,
        &format!("https://develop.roblox.com/v2/places/{place_id}"),
        Some(serde_json::json!({ "maxPlayerCount": size })),
    )?;
    if answer.get("maxPlayerCount").and_then(|v| v.as_u64()) != Some(u64::from(size)) {
        return Err(SessionError::Unexpected("Set the server size"));
    }
    Ok(())
}

/// Turns on "Enable Studio Access to API Services" (Game Settings › Security),
/// so DataStores work in Studio's play tests of this private experience.
/// Roblox answers with the configuration: it must say the access is on.
pub fn allow_studio_api_access(
    web: &Web<'_>,
    universe_id: u64,
    confirmation: WebConfirmation,
) -> Result<()> {
    check(confirmation, universe_id)?;
    let answer = web.call(
        "Allow Studio access to APIs",
        Method::Patch,
        &format!("https://develop.roblox.com/v2/universes/{universe_id}/configuration"),
        Some(serde_json::json!({ "studioAccessToApisAllowed": true })),
    )?;
    if answer
        .get("studioAccessToApisAllowed")
        .and_then(|v| v.as_bool())
        != Some(true)
    {
        return Err(SessionError::Unexpected("Allow Studio access to APIs"));
    }
    Ok(())
}

/// Proof that the creator confirmed changing this experience's page or
/// visibility on the confirmation screen.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct WebConfirmation {
    universe_id: u64,
}

impl WebConfirmation {
    pub fn confirmed_for(universe_id: u64) -> Self {
        Self { universe_id }
    }
}

pub(crate) fn check(confirmation: WebConfirmation, universe_id: u64) -> Result<()> {
    if confirmation.universe_id != universe_id {
        return Err(SessionError::Failed {
            what: "Confirm",
            status: 0,
            message: "the confirmation was for another experience".to_owned(),
        });
    }
    Ok(())
}

/// Roblox's translation endpoint fails (500) on emoji: names drop them and
/// descriptions turn them into bullets.
fn without_emoji(text: &str, replacement: &str) -> String {
    let mut out = String::new();
    let mut chars = text.chars().peekable();
    while let Some(c) = chars.next() {
        if (c as u32) >= 0x10000 {
            out.push_str(replacement);
            while chars.peek() == Some(&'\u{fe0f}') {
                chars.next();
            }
        } else {
            out.push(c);
        }
    }
    out
}

/// What was sent, for the screen.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PageTextSent {
    pub name: String,
    pub languages: Vec<String>,
}

/// The page name and description, then each translation (languages turned
/// on first). Roblox answers 500 for a few seconds right after an update and
/// on several languages in one request, so each language goes on its own
/// with a few tries.
pub fn set_page_text(
    web: &Web<'_>,
    universe_id: u64,
    confirmation: WebConfirmation,
    page: &PageText,
    sleep: &dyn Fn(Duration),
) -> Result<PageTextSent> {
    check(confirmation, universe_id)?;
    web.call(
        "Set the name and description",
        Method::Patch,
        &format!("https://develop.roblox.com/v2/universes/{universe_id}/configuration"),
        Some(serde_json::json!({ "name": page.name, "description": page.description })),
    )?;
    let mut languages = Vec::new();
    if !page.translations.is_empty() {
        let list: Vec<serde_json::Value> = page
            .translations
            .iter()
            .map(|t| {
                serde_json::json!({
                    "languageCodeType": "Language",
                    "languageCode": t.language_code,
                    "delete": false,
                })
            })
            .collect();
        web.call(
            "Turn on the languages",
            Method::Patch,
            &format!(
                "https://gameinternationalization.roblox.com/v1/supported-languages/games/{universe_id}"
            ),
            Some(serde_json::Value::Array(list)),
        )?;
        for translation in &page.translations {
            let item = serde_json::json!({ "data": [{
                "languageCode": translation.language_code,
                "name": without_emoji(&translation.name, "").trim(),
                "description": without_emoji(&translation.description, "•"),
            }]});
            let url = format!(
                "https://gameinternationalization.roblox.com/v1/name-description/games/{universe_id}"
            );
            let mut tries = 0;
            loop {
                tries += 1;
                match web.call("Set a translation", Method::Patch, &url, Some(item.clone())) {
                    Ok(_) => break,
                    Err(SessionError::Failed { status, .. }) if status >= 500 && tries < 4 => {
                        sleep(Duration::from_secs(3 * tries));
                    }
                    Err(error) => return Err(error),
                }
            }
            languages.push(translation.language_code.clone());
        }
    }
    Ok(PageTextSent {
        name: page.name.clone(),
        languages,
    })
}

/// Opens the experience to everyone. Roblox refuses until the Maturity &
/// Compliance questionnaire is answered.
pub fn make_public(web: &Web<'_>, universe_id: u64, confirmation: WebConfirmation) -> Result<()> {
    check(confirmation, universe_id)?;
    web.call(
        "Make the experience public",
        Method::Post,
        &format!("https://develop.roblox.com/v1/universes/{universe_id}/activate"),
        None,
    )
    .map(|_| ())
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use super::*;
    use crate::kit::Translation;

    const SESSION: &str = "_|WARNING:-DO-NOT-SHARE-THIS.--Sharing-this-will-allow-someone-to-log-in-as-you|_ABCDEF0123456789";

    /// Method, URL, JSON body and CSRF token of one call.
    type Seen = (Method, String, Option<String>, Option<String>);

    #[derive(Default)]
    struct Fake {
        answers: RefCell<Vec<WebResponse>>,
        seen: RefCell<Vec<Seen>>,
    }

    impl Fake {
        fn answering(answers: Vec<(u16, &str, Option<&str>)>) -> Self {
            Self {
                answers: RefCell::new(
                    answers
                        .into_iter()
                        .rev()
                        .map(|(status, body, csrf)| WebResponse {
                            status,
                            body: body.to_owned(),
                            csrf: csrf.map(str::to_owned),
                        })
                        .collect(),
                ),
                seen: RefCell::default(),
            }
        }
    }

    impl WebTransport for Fake {
        fn send(
            &self,
            request: &WebRequest<'_>,
            session: &RobloxSession,
            csrf: Option<&str>,
        ) -> std::result::Result<WebResponse, HttpError> {
            assert_eq!(session.expose(), SESSION);
            self.seen.borrow_mut().push((
                request.method,
                request.url.to_owned(),
                request.json.clone(),
                csrf.map(str::to_owned),
            ));
            Ok(self.answers.borrow_mut().pop().expect("an answer"))
        }
    }

    fn session() -> RobloxSession {
        RobloxSession::parse(SESSION).expect("valid")
    }

    #[test]
    fn parse_rejects_junk_and_debug_hides_it() {
        assert!(RobloxSession::parse(&format!(" {SESSION}\n")).is_ok());
        for bad in [
            "",
            "short",
            &format!("{SESSION}; other=1"),
            &format!("{SESSION} x"),
        ] {
            assert_eq!(RobloxSession::parse(bad).err(), Some(SessionError::Invalid));
        }
        assert_eq!(format!("{:?}", session()), "RobloxSession(hidden)");
    }

    #[test]
    fn only_roblox_hosts_get_the_cookie() {
        assert!(roblox_url(
            "https://users.roblox.com/v1/users/authenticated"
        ));
        assert!(roblox_url("https://roblox.com/x"));
        for bad in [
            "http://users.roblox.com/",
            "https://roblox.com.evil.net/",
            "https://evilroblox.com/",
            "https://evil.net/?https://www.roblox.com",
        ] {
            assert!(!roblox_url(bad), "{bad}");
        }
    }

    #[test]
    fn who_reads_the_account_and_401_means_signed_out() {
        let fake = Fake::answering(vec![(
            200,
            r#"{"id":42,"name":"maker","displayName":"Maker"}"#,
            None,
        )]);
        let s = session();
        let account = who(&Web::new(&fake, &s)).expect("account");
        assert_eq!(account.id, 42);
        assert_eq!(account.display_name, "Maker");

        let fake = Fake::answering(vec![(
            401,
            r#"{"errors":[{"message":"Unauthorized"}]}"#,
            None,
        )]);
        assert_eq!(who(&Web::new(&fake, &s)), Err(SessionError::SignedOut));
    }

    #[test]
    fn multipart_fields_are_framed_by_the_boundary() {
        let body = multipart(
            &[
                ("name".into(), "Mover Pass".into()),
                ("price".into(), "149".into()),
            ],
            "B",
        );
        assert_eq!(
            body,
            "--B\r\nContent-Disposition: form-data; name=\"name\"\r\n\r\nMover Pass\r\n--B\r\nContent-Disposition: form-data; name=\"price\"\r\n\r\n149\r\n--B--\r\n"
        );
    }

    #[test]
    fn a_write_retries_once_with_the_csrf_token() {
        let fake = Fake::answering(vec![
            (403, "{}", Some("tok1")),
            (200, r#"{"universeId":7,"rootPlaceId":8}"#, None),
            (200, "{}", None),
            // Studio access to APIs, best effort: a refusal does not undo the experience.
            (400, r#"{"message":"no"}"#, None),
        ]);
        let s = session();
        let made = create_experience(&Web::new(&fake, &s), "Sky Fishing").expect("made");
        assert_eq!(
            made,
            NewExperience {
                universe_id: 7,
                place_id: 8
            }
        );
        let seen = fake.seen.borrow();
        assert_eq!(seen[0].3, None);
        assert_eq!(seen[1].3.as_deref(), Some("tok1"));
        assert_eq!(seen[2].3.as_deref(), Some("tok1"));
        assert!(seen[2].1.ends_with("/v2/universes/7/configuration"));
        assert_eq!(seen[2].2.as_deref(), Some(r#"{"name":"Sky Fishing"}"#));
        assert_eq!(
            seen[3].2.as_deref(),
            Some(r#"{"studioAccessToApisAllowed":true}"#)
        );
    }

    #[test]
    fn server_size_must_come_back_set() {
        let s = session();
        let set = Fake::answering(vec![(200, r#"{"id":9,"maxPlayerCount":8}"#, None)]);
        assert!(
            set_server_size(
                &Web::new(&set, &s),
                7,
                9,
                8,
                WebConfirmation::confirmed_for(7)
            )
            .is_ok()
        );
        assert!(set.seen.borrow()[0].1.ends_with("/v2/places/9"));
        assert_eq!(
            set.seen.borrow()[0].2.as_deref(),
            Some(r#"{"maxPlayerCount":8}"#)
        );
        let ignored = Fake::answering(vec![(200, r#"{"id":9,"maxPlayerCount":50}"#, None)]);
        assert!(
            set_server_size(
                &Web::new(&ignored, &s),
                7,
                9,
                8,
                WebConfirmation::confirmed_for(7)
            )
            .is_err()
        );
        let none = Fake::answering(vec![]);
        assert!(
            set_server_size(
                &Web::new(&none, &s),
                7,
                9,
                0,
                WebConfirmation::confirmed_for(7)
            )
            .is_err()
        );
        assert!(
            set_server_size(
                &Web::new(&none, &s),
                7,
                9,
                8,
                WebConfirmation::confirmed_for(6)
            )
            .is_err()
        );
    }

    #[test]
    fn studio_api_access_must_come_back_on() {
        let s = session();
        let on = Fake::answering(vec![(200, r#"{"studioAccessToApisAllowed":true}"#, None)]);
        assert!(
            allow_studio_api_access(&Web::new(&on, &s), 7, WebConfirmation::confirmed_for(7))
                .is_ok()
        );
        let ignored = Fake::answering(vec![(200, r#"{"name":"x"}"#, None)]);
        assert!(
            allow_studio_api_access(
                &Web::new(&ignored, &s),
                7,
                WebConfirmation::confirmed_for(7)
            )
            .is_err()
        );
        let other = Fake::answering(vec![]);
        assert!(
            allow_studio_api_access(&Web::new(&other, &s), 7, WebConfirmation::confirmed_for(8))
                .is_err()
        );
    }

    #[test]
    fn errors_never_carry_the_session() {
        let fake = Fake::answering(vec![(400, r#"{"message":"bad name"}"#, None)]);
        let s = session();
        let error = make_public(&Web::new(&fake, &s), 5, WebConfirmation::confirmed_for(5))
            .expect_err("fails");
        assert!(!error.to_string().contains("WARNING"));
        assert!(error.to_string().contains("bad name"));
    }

    #[test]
    fn confirmation_must_match_the_experience() {
        let fake = Fake::answering(vec![]);
        let s = session();
        assert!(make_public(&Web::new(&fake, &s), 5, WebConfirmation::confirmed_for(6)).is_err());
        assert!(fake.seen.borrow().is_empty());
    }

    #[test]
    fn page_text_sends_each_language_alone_and_retries_500() {
        let fake = Fake::answering(vec![
            (200, "{}", None),
            (200, "{}", None),
            (500, "{}", None),
            (200, "{}", None),
            (200, "{}", None),
        ]);
        let page = PageText {
            name: "Sky Fishing".to_owned(),
            description: "Fish the sky".to_owned(),
            translations: vec![
                Translation {
                    language_code: "pt".to_owned(),
                    name: "Pesca no Céu 🎣".to_owned(),
                    description: "Pesque 🎣️ o céu".to_owned(),
                },
                Translation {
                    language_code: "zh-hans".to_owned(),
                    name: "天空钓鱼".to_owned(),
                    description: "钓天空".to_owned(),
                },
            ],
        };
        let slept = RefCell::new(Vec::new());
        let s = session();
        let sent = set_page_text(
            &Web::new(&fake, &s),
            9,
            WebConfirmation::confirmed_for(9),
            &page,
            &|d| slept.borrow_mut().push(d),
        )
        .expect("sent");
        assert_eq!(sent.languages, vec!["pt", "zh-hans"]);
        assert_eq!(*slept.borrow(), vec![Duration::from_secs(3)]);
        let seen = fake.seen.borrow();
        assert_eq!(seen.len(), 5);
        let pt = seen[2].2.as_deref().expect("body");
        assert!(pt.contains(r#""name":"Pesca no Céu""#), "{pt}");
        assert!(pt.contains("Pesque • o céu"), "{pt}");
    }
}
