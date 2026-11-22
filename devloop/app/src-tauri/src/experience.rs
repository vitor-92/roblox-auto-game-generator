//! Turning a link the creator copies from Roblox into the two ids publishing
//! needs (the experience and its start place), with Roblox's public lookups:
//! no key, no account. Pure parsing first, so it can be tested.

use pilotblox_roblox::Transport;
use pilotblox_roblox::http::{Body, Method, Request};
use serde::Serialize;

use crate::backend::CommandError;

/// What a pasted link points at.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Pasted {
    /// A Creator Hub page of the experience.
    Universe(u64),
    /// A roblox.com game page (any place of the experience).
    Place(u64),
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Experience {
    pub universe_id: u64,
    pub place_id: u64,
    pub name: Option<String>,
}

fn number_after(text: &str, marker: &str) -> Option<u64> {
    let start = text.find(marker)? + marker.len();
    let digits: String = text[start..]
        .chars()
        .take_while(char::is_ascii_digit)
        .collect();
    digits.parse().ok().filter(|n| *n > 0)
}

/// Reads a Creator Hub or roblox.com link. `None` when it is neither.
pub fn parse_link(link: &str) -> Option<Pasted> {
    let link = link.trim();
    let lower = link.to_ascii_lowercase();
    let host = lower
        .strip_prefix("https://")
        .or_else(|| lower.strip_prefix("http://"))
        .unwrap_or(&lower);
    if host.starts_with("create.roblox.com/") {
        return number_after(&lower, "/experiences/").map(Pasted::Universe);
    }
    let roblox = host.starts_with("www.roblox.com/")
        || host.starts_with("roblox.com/")
        || host.starts_with("web.roblox.com/");
    if roblox {
        return number_after(&lower, "/games/")
            .or_else(|| number_after(&lower, "placeid="))
            .map(Pasted::Place);
    }
    None
}

fn not_found() -> CommandError {
    CommandError::new(
        "experience_not_found",
        "Roblox did not find this experience; check the link",
    )
}

fn get_json(transport: &dyn Transport, url: &str) -> Result<serde_json::Value, CommandError> {
    let response = transport
        .send(&Request {
            method: Method::Get,
            url,
            api_key: None,
            bearer: None,
            body: Body::Empty,
        })
        .map_err(|e| CommandError::new("roblox_unreachable", e))?;
    if response.status == 404 || response.status == 400 {
        return Err(not_found());
    }
    if response.status != 200 {
        return Err(CommandError::new(
            "roblox_unreachable",
            format!("Roblox answered {}", response.status),
        ));
    }
    serde_json::from_str(&response.body).map_err(|_| not_found())
}

/// The experience's ids and name, from either kind of link. The place is
/// always the start place, the one publishing replaces.
pub fn resolve(transport: &dyn Transport, link: &str) -> Result<Experience, CommandError> {
    let pasted = parse_link(link).ok_or_else(|| {
        CommandError::new(
            "bad_experience_link",
            "paste the link of the experience's page on Creator Hub or roblox.com",
        )
    })?;
    let universe = match pasted {
        Pasted::Universe(id) => id,
        Pasted::Place(place) => get_json(
            transport,
            &format!("https://apis.roblox.com/universes/v1/places/{place}/universe"),
        )?
        .get("universeId")
        .and_then(serde_json::Value::as_u64)
        .ok_or_else(not_found)?,
    };
    // The develop lookup also answers for a private experience (every new one
    // is private); the games lookup shows those as "[TITLE UNAVAILABLE]" with
    // place 0, so it is only the fallback.
    let (place_id, name) = match get_json(
        transport,
        &format!("https://develop.roblox.com/v1/universes/{universe}"),
    ) {
        Ok(found) => start_place(&found),
        Err(_) => (0, None),
    };
    let (place_id, name) = if place_id > 0 {
        (place_id, name)
    } else {
        let games = get_json(
            transport,
            &format!("https://games.roblox.com/v1/games?universeIds={universe}"),
        )?;
        start_place(
            games
                .get("data")
                .and_then(|d| d.get(0))
                .ok_or_else(not_found)?,
        )
    };
    if place_id == 0 {
        return Err(CommandError::new(
            "experience_no_place",
            "this experience has no published place yet: publish it from Roblox Studio first",
        ));
    }
    Ok(Experience {
        universe_id: universe,
        place_id,
        name,
    })
}

/// The start place and name of a lookup's answer; Roblox's placeholders for
/// what it does not show count as missing.
fn start_place(game: &serde_json::Value) -> (u64, Option<String>) {
    let place = game
        .get("rootPlaceId")
        .and_then(serde_json::Value::as_u64)
        .unwrap_or(0);
    let name = game
        .get("name")
        .and_then(serde_json::Value::as_str)
        .filter(|n| !n.is_empty() && !n.starts_with("[TITLE UNAVAILABLE"))
        .map(str::to_owned);
    (place, name)
}

#[cfg(test)]
mod tests {
    use super::*;
    use pilotblox_roblox::http::{HttpError, Response};
    use std::cell::RefCell;

    #[test]
    fn reads_every_link_the_creator_can_copy() {
        for (link, want) in [
            (
                "https://create.roblox.com/dashboard/creations/experiences/13058/overview",
                Some(Pasted::Universe(13058)),
            ),
            (
                "create.roblox.com/dashboard/creations/experiences/13058",
                Some(Pasted::Universe(13058)),
            ),
            (
                "https://www.roblox.com/games/1818/Classic-Crossroads",
                Some(Pasted::Place(1818)),
            ),
            (
                "https://www.roblox.com/pt/games/1818/Crossroads?x=1",
                Some(Pasted::Place(1818)),
            ),
            (
                "https://www.roblox.com/games/start?placeId=1818&launchData=x",
                Some(Pasted::Place(1818)),
            ),
            ("roblox.com/games/1818", Some(Pasted::Place(1818))),
            ("1818", None),
            ("https://evil.example/games/1818", None),
            ("https://create.roblox.com/dashboard/creations", None),
            ("https://www.roblox.com/games/0/x", None),
        ] {
            assert_eq!(parse_link(link), want, "{link}");
        }
    }

    struct Fake(RefCell<Vec<String>>);
    impl Transport for Fake {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            self.0.borrow_mut().push(request.url.to_owned());
            assert!(request.api_key.is_none() && request.bearer.is_none());
            let (status, body) = if request.url.contains("/places/1818/universe") {
                (200, r#"{"universeId":13058}"#)
            } else if request.url.ends_with("/v1/universes/13058") {
                // A public experience: the develop lookup has it.
                (
                    200,
                    r#"{"id":13058,"rootPlaceId":1818,"name":"Crossroads"}"#,
                )
            } else if request.url.ends_with("/v1/universes/777") {
                // A private one: the games lookup only shows placeholders, the develop one has it.
                (
                    200,
                    r#"{"id":777,"rootPlaceId":7770,"name":"Window Mail","privacyType":"Private"}"#,
                )
            } else if request.url.ends_with("universeIds=777") {
                (
                    200,
                    r#"{"data":[{"id":0,"rootPlaceId":0,"name":"[TITLE UNAVAILABLE]"}]}"#,
                )
            } else if request.url.ends_with("/v1/universes/555") {
                // Created but never published: no place yet.
                (200, r#"{"id":555,"rootPlaceId":0,"name":"Draft"}"#)
            } else if request.url.ends_with("universeIds=555") {
                (
                    200,
                    r#"{"data":[{"id":0,"rootPlaceId":0,"name":"[TITLE UNAVAILABLE]"}]}"#,
                )
            } else if request.url.contains("develop.roblox.com") {
                (404, "{}")
            } else {
                (200, r#"{"data":[]}"#)
            };
            Ok(Response {
                status,
                body: body.to_owned(),
            })
        }
    }

    #[test]
    fn resolves_both_kinds_to_the_start_place() {
        let fake = Fake(RefCell::new(Vec::new()));
        let want = Experience {
            universe_id: 13058,
            place_id: 1818,
            name: Some("Crossroads".into()),
        };
        assert_eq!(
            resolve(&fake, "https://www.roblox.com/games/1818/x").unwrap(),
            want
        );
        assert_eq!(
            resolve(
                &fake,
                "https://create.roblox.com/dashboard/creations/experiences/13058/overview"
            )
            .unwrap(),
            want
        );
        assert_eq!(
            resolve(
                &fake,
                "https://create.roblox.com/dashboard/creations/experiences/99/overview"
            )
            .unwrap_err()
            .code,
            "experience_not_found"
        );
        assert_eq!(
            resolve(&fake, "hello").unwrap_err().code,
            "bad_experience_link"
        );
        // A private experience: its real place and name, never place 0.
        let private = resolve(
            &fake,
            "https://create.roblox.com/dashboard/creations/experiences/777/overview",
        )
        .unwrap();
        assert_eq!(
            (private.place_id, private.name.as_deref()),
            (7770, Some("Window Mail"))
        );
        // Not published yet: says so instead of saving place 0.
        assert_eq!(
            resolve(
                &fake,
                "https://create.roblox.com/dashboard/creations/experiences/555/overview"
            )
            .unwrap_err()
            .code,
            "experience_no_place"
        );
    }
}
