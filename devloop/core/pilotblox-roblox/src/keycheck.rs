//! Checks an Open Cloud key before anything uses it: is it valid, enabled,
//! not expired, and does it have the permissions each PilotBlox action needs?
//! The answer is a list of problems in plain words, each with a stable code
//! the interface translates.

use serde::{Deserialize, Serialize};

use crate::http::{Body, HttpError, Method, Request, Transport};
use crate::vault::OpenCloudKey;

pub const INTROSPECT_URL: &str = "https://apis.roblox.com/api-keys/v1/introspect";

/// What the app does with the key, and the Open Cloud permission it needs.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Action {
    PublishPlace,
    DeveloperProducts,
    GamePageImages,
}

impl Action {
    pub const ALL: [Action; 3] = [
        Action::PublishPlace,
        Action::DeveloperProducts,
        Action::GamePageImages,
    ];

    /// `(scope, operations)` this action needs. Names as on the Creator
    /// Hub's API key page.
    pub fn needs(self) -> (&'static str, &'static [&'static str]) {
        match self {
            Action::PublishPlace => ("universe-places", &["write"]),
            Action::DeveloperProducts => ("developer-product", &["read", "write"]),
            Action::GamePageImages => ("asset", &["read", "write"]),
        }
    }

    /// Plain explanation of what stops working without it.
    pub fn explain(self) -> &'static str {
        match self {
            Action::PublishPlace => "PilotBlox cannot publish your game (saved or live versions)",
            Action::DeveloperProducts => {
                "PilotBlox cannot create or update developer products (things players buy)"
            }
            Action::GamePageImages => "PilotBlox cannot upload the game icon and thumbnails",
        }
    }
}

/// The introspection answer, tolerant of fields we do not use.
#[derive(Debug, Clone, Default, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "camelCase", default)]
pub struct KeyInfo {
    pub name: Option<String>,
    pub enabled: Option<bool>,
    pub expired: Option<bool>,
    pub expiration_time: Option<String>,
    pub scopes: Vec<ScopeGrant>,
}

#[derive(Debug, Clone, Default, Deserialize, PartialEq, Eq)]
#[serde(default)]
pub struct ScopeGrant {
    pub name: String,
    pub operations: Vec<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(tag = "code", rename_all = "snake_case")]
pub enum Problem {
    /// Roblox does not recognise the key (mistyped, deleted or regenerated).
    Rejected,
    Disabled,
    Expired,
    Missing {
        action: Action,
        scope: String,
        operations: Vec<String>,
        message: String,
    },
}

impl Problem {
    pub fn message(&self) -> String {
        match self {
            Problem::Rejected => "Roblox does not recognise this key. Copy it again from the Creator Hub (Credentials page); a regenerated key replaces the old one.".to_owned(),
            Problem::Disabled => "This key is turned off in the Creator Hub. Turn it on, or create a new one.".to_owned(),
            Problem::Expired => "This key has expired. Create a new one in the Creator Hub, or extend its expiration date.".to_owned(),
            Problem::Missing { message, .. } => message.clone(),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct KeyReport {
    pub name: Option<String>,
    pub expiration_time: Option<String>,
    pub problems: Vec<Problem>,
}

impl KeyReport {
    pub fn ok(&self) -> bool {
        self.problems.is_empty()
    }

    /// True if `action` can run with this key.
    pub fn allows(&self, action: Action) -> bool {
        !self.problems.iter().any(|p| match p {
            Problem::Missing {
                action: missing, ..
            } => *missing == action,
            _ => true,
        })
    }
}

#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum CheckError {
    #[error(transparent)]
    Http(#[from] HttpError),
    #[error("Roblox answered {status} while checking the key; try again in a minute")]
    Unexpected { status: u16 },
    #[error("Roblox's answer about the key could not be read")]
    BadAnswer,
}

/// Compares what the key grants with what each action needs. Pure.
pub fn evaluate(info: &KeyInfo) -> KeyReport {
    let mut problems = Vec::new();
    if info.enabled == Some(false) {
        problems.push(Problem::Disabled);
    }
    if info.expired == Some(true) {
        problems.push(Problem::Expired);
    }
    for action in Action::ALL {
        let (scope, operations) = action.needs();
        let granted: Vec<&str> = info
            .scopes
            .iter()
            .filter(|grant| grant.name.eq_ignore_ascii_case(scope))
            .flat_map(|grant| grant.operations.iter().map(String::as_str))
            .collect();
        let missing: Vec<String> = operations
            .iter()
            .filter(|op| !granted.iter().any(|g| g.eq_ignore_ascii_case(op)))
            .map(|op| (*op).to_owned())
            .collect();
        if !missing.is_empty() {
            let message = format!(
                "{}. In the Creator Hub, edit the key and add \"{}\" with {} for your game.",
                action.explain(),
                scope,
                missing
                    .iter()
                    .map(|op| format!("\"{op}\""))
                    .collect::<Vec<_>>()
                    .join(" and ")
            );
            problems.push(Problem::Missing {
                action,
                scope: scope.to_owned(),
                operations: missing,
                message,
            });
        }
    }
    KeyReport {
        name: info.name.clone(),
        expiration_time: info.expiration_time.clone(),
        problems,
    }
}

/// Asks Roblox about the key and evaluates it. The key travels only to
/// Roblox, in the request body this endpoint expects.
pub fn check_key(transport: &dyn Transport, key: &OpenCloudKey) -> Result<KeyReport, CheckError> {
    let body = serde_json::json!({ "apiKey": key.expose() }).to_string();
    let response = transport.send(&Request {
        bearer: None,
        method: Method::Post,
        url: INTROSPECT_URL,
        api_key: None,
        body: Body::Json(body),
    })?;
    match response.status {
        200 => {
            let info: KeyInfo =
                serde_json::from_str(&response.body).map_err(|_| CheckError::BadAnswer)?;
            Ok(evaluate(&info))
        }
        400 | 401 | 403 | 404 => Ok(KeyReport {
            name: None,
            expiration_time: None,
            problems: vec![Problem::Rejected],
        }),
        status => Err(CheckError::Unexpected { status }),
    }
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use super::*;
    use crate::http::Response;

    fn info(json: &str) -> KeyInfo {
        serde_json::from_str(json).unwrap()
    }

    const FULL: &str = r#"{
        "name": "devloop", "authorizedUserId": 1, "enabled": true, "expired": false,
        "expirationTime": "2027-01-01T00:00:00Z",
        "scopes": [
            { "name": "universe-places", "operations": ["write"] },
            { "name": "developer-product", "operations": ["read", "write"] },
            { "name": "asset", "operations": ["read", "write"] },
            { "name": "universe-datastores.objects", "operations": ["read"] }
        ]
    }"#;

    #[test]
    fn a_full_key_has_no_problems() {
        let report = evaluate(&info(FULL));
        assert!(report.ok(), "{:?}", report.problems);
        assert_eq!(report.name.as_deref(), Some("devloop"));
        assert!(Action::ALL.iter().all(|a| report.allows(*a)));
    }

    #[test]
    fn missing_operations_are_named_in_plain_words() {
        let report = evaluate(&info(
            r#"{ "enabled": true, "expired": false, "scopes": [
                { "name": "developer-product", "operations": ["read"] },
                { "name": "asset", "operations": ["read", "write"] } ] }"#,
        ));
        assert_eq!(report.problems.len(), 2);
        assert!(!report.allows(Action::PublishPlace));
        assert!(!report.allows(Action::DeveloperProducts));
        assert!(report.allows(Action::GamePageImages));
        match &report.problems[1] {
            Problem::Missing {
                action,
                operations,
                message,
                ..
            } => {
                assert_eq!(*action, Action::DeveloperProducts);
                assert_eq!(operations, &["write"]);
                assert!(
                    message.contains("\"developer-product\" with \"write\""),
                    "{message}"
                );
            }
            other => panic!("{other:?}"),
        }
    }

    #[test]
    fn disabled_and_expired_block_everything() {
        let report = evaluate(&info(
            r#"{ "enabled": false, "expired": true, "scopes": [] }"#,
        ));
        assert_eq!(
            &report.problems[..2],
            &[Problem::Disabled, Problem::Expired]
        );
        assert!(Action::ALL.iter().all(|a| !report.allows(*a)));
        // Problems serialize with a stable code for the interface.
        let json = serde_json::to_value(&report.problems[2]).unwrap();
        assert_eq!(json["code"], "missing");
        assert_eq!(json["action"], "publish_place");
    }

    /// Method, URL, body and whether an x-api-key header was sent.
    type Seen = (Method, String, Option<String>, bool);

    struct Fake {
        response: Result<Response, HttpError>,
        seen: RefCell<Vec<Seen>>,
    }

    impl Transport for Fake {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            self.seen.borrow_mut().push((
                request.method,
                request.url.to_owned(),
                match &request.body {
                    Body::Json(text) => Some(text.clone()),
                    _ => None,
                },
                request.api_key.is_some(),
            ));
            self.response.clone()
        }
    }

    fn fake(status: u16, body: &str) -> Fake {
        Fake {
            response: Ok(Response {
                status,
                body: body.to_owned(),
            }),
            seen: RefCell::new(Vec::new()),
        }
    }

    #[test]
    fn check_key_posts_to_introspection_and_maps_answers() {
        let key = OpenCloudKey::parse("the-key-0123456789-abcdefgh").unwrap();

        let ok = fake(200, FULL);
        assert!(check_key(&ok, &key).unwrap().ok());
        let seen = ok.seen.borrow();
        assert_eq!(
            (seen[0].0, seen[0].1.as_str(), seen[0].3),
            (Method::Post, INTROSPECT_URL, false)
        );
        assert_eq!(
            serde_json::from_str::<serde_json::Value>(seen[0].2.as_deref().unwrap()).unwrap()["apiKey"],
            "the-key-0123456789-abcdefgh"
        );

        assert_eq!(
            check_key(&fake(401, "{}"), &key).unwrap().problems,
            [Problem::Rejected]
        );
        assert_eq!(
            check_key(&fake(503, ""), &key).err(),
            Some(CheckError::Unexpected { status: 503 })
        );
        assert_eq!(
            check_key(&fake(200, "<html>"), &key).err(),
            Some(CheckError::BadAnswer)
        );

        let down = Fake {
            response: Err(HttpError::Network("dns".into())),
            seen: RefCell::new(Vec::new()),
        };
        let error = check_key(&down, &key).unwrap_err();
        assert!(!error.to_string().contains("the-key"), "{error}");
    }
}
