//! Game passes (bought once, kept for good), created on the creator's
//! experience with their Roblox sign-in: Open Cloud keys rarely carry the
//! `game-pass:write` scope, and without it Roblox may answer "done" and change
//! nothing. The project lists them in `passes.json` (key, name, price,
//! description); passes that already exist with the same name are reused, so
//! running it again creates nothing twice. Creating asks the creator first.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use crate::http::Method;
use crate::session::{Result, SessionError, Web, WebConfirmation, check};

/// One pass as the project's `passes.json` lists it.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PassSpec {
    /// The game's own name for it (what the code looks up).
    pub key: String,
    pub name: String,
    /// Robux.
    pub price: u64,
    #[serde(default)]
    pub description: String,
}

/// A pass already on the experience.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ExistingPass {
    pub id: u64,
    pub name: String,
}

/// What creating would do: the passes to create and the ones kept (key, id).
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PassPlan {
    pub universe_id: u64,
    pub create: Vec<PassSpec>,
    pub reuse: Vec<(String, u64)>,
}

const NAME_LIMIT: usize = 50;
const DESCRIPTION_LIMIT: usize = 1000;

fn invalid(message: String) -> SessionError {
    SessionError::Failed {
        what: "passes.json",
        status: 0,
        message,
    }
}

/// Keys unique and code-like, names short and unique, prices at least 1 Robux.
pub fn validate_passes(passes: &[PassSpec]) -> Result<()> {
    let mut keys = std::collections::HashSet::new();
    let mut names = std::collections::HashSet::new();
    for pass in passes {
        let key_ok = !pass.key.is_empty()
            && pass
                .key
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || c == '_');
        if !key_ok || !keys.insert(pass.key.clone()) {
            return Err(invalid(format!("bad or repeated key \"{}\"", pass.key)));
        }
        let name = pass.name.trim();
        if name.is_empty() || name.chars().count() > NAME_LIMIT {
            return Err(invalid(format!(
                "the name of \"{}\" must have 1 to {NAME_LIMIT} characters",
                pass.key
            )));
        }
        if !names.insert(name.to_lowercase()) {
            return Err(invalid(format!("two passes are named \"{name}\"")));
        }
        if pass.price == 0 || pass.price > 1_000_000_000 {
            return Err(invalid(format!(
                "the price of \"{}\" must be at least 1 Robux",
                pass.key
            )));
        }
        if pass.description.chars().count() > DESCRIPTION_LIMIT {
            return Err(invalid(format!(
                "the description of \"{}\" is longer than {DESCRIPTION_LIMIT} characters",
                pass.key
            )));
        }
    }
    Ok(())
}

fn base(universe_id: u64) -> String {
    format!("https://apis.roblox.com/game-passes/v1/universes/{universe_id}/game-passes")
}

/// Every pass on the experience (all pages).
pub fn list_passes(web: &Web<'_>, universe_id: u64) -> Result<Vec<ExistingPass>> {
    let mut found = Vec::new();
    let mut token = String::new();
    for _ in 0..20 {
        let mut url = format!("{}/creator?pageSize=100", base(universe_id));
        if !token.is_empty() {
            url.push_str(&format!("&pageToken={token}"));
        }
        let page = web.get("List the game passes", &url)?;
        let items = page
            .get("gamePasses")
            .and_then(|v| v.as_array())
            .ok_or(SessionError::Unexpected("List the game passes"))?;
        for item in items {
            let id = item.get("gamePassId").and_then(|v| v.as_u64());
            let name = item.get("name").and_then(|v| v.as_str());
            if let (Some(id), Some(name)) = (id, name) {
                found.push(ExistingPass {
                    id,
                    name: name.to_owned(),
                });
            }
        }
        token = page
            .get("nextPageToken")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_owned();
        if token.is_empty() {
            break;
        }
    }
    Ok(found)
}

/// Passes with a name already on the experience are kept; the rest are created.
pub fn plan_from(universe_id: u64, specs: &[PassSpec], existing: &[ExistingPass]) -> PassPlan {
    let mut create = Vec::new();
    let mut reuse = Vec::new();
    for spec in specs {
        let same = existing
            .iter()
            .find(|e| e.name.trim().eq_ignore_ascii_case(spec.name.trim()));
        match same {
            Some(pass) => reuse.push((spec.key.clone(), pass.id)),
            None => create.push(spec.clone()),
        }
    }
    PassPlan {
        universe_id,
        create,
        reuse,
    }
}

pub fn plan_passes(web: &Web<'_>, universe_id: u64, specs: &[PassSpec]) -> Result<PassPlan> {
    validate_passes(specs)?;
    Ok(plan_from(
        universe_id,
        specs,
        &list_passes(web, universe_id)?,
    ))
}

/// Creates the plan's new passes (on sale at their price) and returns every
/// key's pass id, kept and new. Each one is read back: a pass that does not
/// show up was not made.
pub fn apply_passes(
    web: &Web<'_>,
    plan: &PassPlan,
    confirmation: WebConfirmation,
) -> Result<BTreeMap<String, u64>> {
    check(confirmation, plan.universe_id)?;
    let mut ids: BTreeMap<String, u64> = plan.reuse.iter().cloned().collect();
    for spec in &plan.create {
        let made = web.call_form(
            "Create the game pass",
            Method::Post,
            &base(plan.universe_id),
            vec![
                ("name".to_owned(), spec.name.trim().to_owned()),
                ("description".to_owned(), spec.description.trim().to_owned()),
                ("isForSale".to_owned(), "true".to_owned()),
                ("price".to_owned(), spec.price.to_string()),
            ],
        )?;
        let id = made
            .get("gamePassId")
            .and_then(|v| v.as_u64())
            .filter(|id| *id > 0)
            .ok_or(SessionError::Unexpected("Create the game pass"))?;
        ids.insert(spec.key.clone(), id);
    }
    if !plan.create.is_empty() {
        let now = list_passes(web, plan.universe_id)?;
        for spec in &plan.create {
            let id = ids[&spec.key];
            if !now.iter().any(|p| p.id == id) {
                return Err(SessionError::Failed {
                    what: "Create the game pass",
                    status: 0,
                    message: format!("\"{}\" did not show up on the experience", spec.name),
                });
            }
        }
    }
    Ok(ids)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::http::HttpError;
    use crate::session::{RobloxSession, WebRequest, WebResponse, WebTransport};
    use std::cell::RefCell;

    const SESSION: &str = "_|WARNING:-DO-NOT-SHARE-THIS.--Sharing-this-will-allow-someone-to-log-in-as-you|_ABCDEF0123456789";

    fn spec(key: &str, name: &str, price: u64) -> PassSpec {
        PassSpec {
            key: key.into(),
            name: name.into(),
            price,
            description: String::new(),
        }
    }

    #[test]
    fn checks_the_list() {
        assert!(
            validate_passes(&[
                spec("mover", "Mover Pass", 149),
                spec("double_pay", "Double Pay", 199)
            ])
            .is_ok()
        );
        assert!(validate_passes(&[spec("a", "X", 1), spec("a", "Y", 1)]).is_err());
        assert!(validate_passes(&[spec("a", "Same", 1), spec("b", "same", 1)]).is_err());
        assert!(validate_passes(&[spec("a b", "X", 1)]).is_err());
        assert!(validate_passes(&[spec("a", "", 1)]).is_err());
        assert!(validate_passes(&[spec("a", "X", 0)]).is_err());
        assert!(validate_passes(&[spec("a", &"n".repeat(51), 5)]).is_err());
    }

    #[test]
    fn keeps_passes_with_the_same_name() {
        let plan = plan_from(
            7,
            &[
                spec("mover", "Mover Pass", 149),
                spec("yard", "Bigger Yard", 99),
            ],
            &[ExistingPass {
                id: 55,
                name: " mover pass ".into(),
            }],
        );
        assert_eq!(plan.reuse, vec![("mover".to_owned(), 55)]);
        assert_eq!(plan.create, vec![spec("yard", "Bigger Yard", 99)]);
    }

    /// Method, URL and form of each call.
    type Seen = (Method, String, Option<Vec<(String, String)>>);

    struct Fake {
        answers: RefCell<Vec<(u16, String)>>,
        seen: RefCell<Vec<Seen>>,
    }

    impl Fake {
        fn answering(answers: &[(u16, &str)]) -> Self {
            Self {
                answers: RefCell::new(
                    answers
                        .iter()
                        .rev()
                        .map(|(s, b)| (*s, (*b).to_owned()))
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
            _session: &RobloxSession,
            _csrf: Option<&str>,
        ) -> std::result::Result<WebResponse, HttpError> {
            self.seen.borrow_mut().push((
                request.method,
                request.url.to_owned(),
                request.form.clone(),
            ));
            let (status, body) = self.answers.borrow_mut().pop().expect("an answer");
            Ok(WebResponse {
                status,
                body,
                csrf: None,
            })
        }
    }

    #[test]
    fn creates_on_sale_reads_back_and_needs_the_confirmation() {
        let session = RobloxSession::parse(SESSION).unwrap();
        let fake = Fake::answering(&[
            (
                200,
                r#"{"gamePasses":[{"gamePassId":55,"name":"Mover Pass"}],"nextPageToken":""}"#,
            ),
            (200, r#"{"gamePassId":66,"name":"Bigger Yard"}"#),
            (
                200,
                r#"{"gamePasses":[{"gamePassId":55,"name":"Mover Pass"},{"gamePassId":66,"name":"Bigger Yard"}],"nextPageToken":""}"#,
            ),
        ]);
        let web = Web::new(&fake, &session);
        let plan = plan_passes(
            &web,
            7,
            &[
                spec("mover", "Mover Pass", 149),
                spec("yard", "Bigger Yard", 99),
            ],
        )
        .unwrap();
        assert!(apply_passes(&web, &plan, WebConfirmation::confirmed_for(8)).is_err());
        let ids = apply_passes(&web, &plan, WebConfirmation::confirmed_for(7)).unwrap();
        assert_eq!(ids.get("mover"), Some(&55));
        assert_eq!(ids.get("yard"), Some(&66));
        let seen = fake.seen.borrow();
        assert_eq!(
            seen[0].1,
            "https://apis.roblox.com/game-passes/v1/universes/7/game-passes/creator?pageSize=100"
        );
        assert_eq!(seen[1].0, Method::Post);
        assert_eq!(
            seen[1].1,
            "https://apis.roblox.com/game-passes/v1/universes/7/game-passes"
        );
        let form = seen[1].2.clone().unwrap();
        assert!(form.contains(&("isForSale".to_owned(), "true".to_owned())));
        assert!(form.contains(&("price".to_owned(), "99".to_owned())));
        assert!(form.contains(&("name".to_owned(), "Bigger Yard".to_owned())));
    }

    #[test]
    fn a_pass_that_does_not_show_up_is_an_error() {
        let session = RobloxSession::parse(SESSION).unwrap();
        let fake = Fake::answering(&[
            (200, r#"{"gamePassId":66}"#),
            (200, r#"{"gamePasses":[],"nextPageToken":""}"#),
        ]);
        let web = Web::new(&fake, &session);
        let plan = PassPlan {
            universe_id: 7,
            create: vec![spec("yard", "Bigger Yard", 99)],
            reuse: vec![],
        };
        assert!(apply_passes(&web, &plan, WebConfirmation::confirmed_for(7)).is_err());
    }
}
