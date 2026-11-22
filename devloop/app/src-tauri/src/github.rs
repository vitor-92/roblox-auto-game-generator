//! Creating the game's repository on GitHub when a new game is created
//! (only when the creator asks for it). The creator's access token comes from
//! the system vault and goes only to api.github.com; the repository is private
//! by default, and the project's remote and first push reuse the code screen's
//! sync (`pilotblox_projects::remote`).

use pilotblox_roblox::http::{Body, Method, Request, Transport};
use serde::{Deserialize, Serialize};

use crate::backend::CommandError;

pub const API: &str = "https://api.github.com/user/repos";
/// Where the creator makes a token with the `repo` scope (fixed address, opened in the browser).
pub const TOKEN_PAGE: &str =
    "https://github.com/settings/tokens/new?scopes=repo&description=PilotBlox";

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CreatedRepo {
    /// `owner/name`.
    pub full_name: String,
    /// The page on github.com.
    pub html_url: String,
    /// The HTTPS address git uses.
    pub clone_url: String,
}

#[derive(Deserialize)]
struct Answer {
    full_name: String,
    html_url: String,
    clone_url: String,
}

/// A repository name GitHub accepts, from the game's name: letters, digits,
/// `-`, `_` and `.`; anything else becomes `-`; at most 100 characters.
pub fn repo_name(name: &str) -> String {
    let mut out = String::new();
    for c in name.trim().chars() {
        let keep = c.is_ascii_alphanumeric() || matches!(c, '-' | '_' | '.');
        let next = if keep { c } else { '-' };
        if next == '-' && out.ends_with('-') {
            continue;
        }
        out.push(next);
    }
    let trimmed: String = out
        .trim_matches(|c| c == '-' || c == '.')
        .chars()
        .take(100)
        .collect();
    let trimmed = trimmed.trim_end_matches(['-', '.']).to_owned();
    if trimmed.is_empty() {
        "roblox-game".to_owned()
    } else {
        trimmed
    }
}

/// Creates the repository in the token owner's account.
pub fn create_repo(
    transport: &dyn Transport,
    token: &str,
    name: &str,
    private: bool,
) -> Result<CreatedRepo, CommandError> {
    let body = serde_json::json!({
        "name": repo_name(name),
        "private": private,
        "description": "Roblox game made with PilotBlox",
        "auto_init": false,
    });
    let response = transport
        .send(&Request {
            method: Method::Post,
            url: API,
            api_key: None,
            bearer: Some(token),
            body: Body::Json(body.to_string()),
        })
        .map_err(|e| CommandError::new("offline", e))?;
    match response.status {
        201 => {
            let answer: Answer = serde_json::from_str(&response.body).map_err(|_| {
                CommandError::new("github_failed", "GitHub gave an unreadable answer")
            })?;
            if !answer.clone_url.starts_with("https://github.com/") {
                return Err(CommandError::new(
                    "github_failed",
                    "GitHub gave an unexpected address",
                ));
            }
            Ok(CreatedRepo {
                full_name: answer.full_name,
                html_url: answer.html_url,
                clone_url: answer.clone_url,
            })
        }
        401 => Err(CommandError::new(
            "github_token_rejected",
            "GitHub did not accept the access token",
        )),
        403 | 404 => Err(CommandError::new(
            "github_forbidden",
            "the access token cannot create repositories (it needs the repo scope)",
        )),
        422 => Err(CommandError::new(
            "repo_exists",
            "a repository with this name already exists in your GitHub account",
        )),
        status => Err(CommandError::new(
            "github_failed",
            format!("GitHub answered {status}"),
        )),
    }
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use pilotblox_roblox::http::{HttpError, Response};

    use super::*;

    struct FakeGitHub {
        status: u16,
        body: String,
        seen: RefCell<Vec<(String, Option<String>, String)>>,
    }

    impl Transport for FakeGitHub {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            let body = match &request.body {
                Body::Json(text) => text.clone(),
                _ => String::new(),
            };
            self.seen.borrow_mut().push((
                request.url.to_owned(),
                request.bearer.map(str::to_owned),
                body,
            ));
            Ok(Response {
                status: self.status,
                body: self.body.clone(),
            })
        }
    }

    fn github(status: u16, body: &str) -> FakeGitHub {
        FakeGitHub {
            status,
            body: body.to_owned(),
            seen: RefCell::new(Vec::new()),
        }
    }

    #[test]
    fn names_become_names_github_accepts() {
        assert_eq!(repo_name("Pancake Skyscraper"), "Pancake-Skyscraper");
        assert_eq!(repo_name("  Fish!! Quest  2 "), "Fish-Quest-2");
        assert_eq!(repo_name("café ☕"), "caf");
        assert_eq!(repo_name("..."), "roblox-game");
        assert_eq!(repo_name(&"a".repeat(150)).len(), 100);
    }

    #[test]
    fn creates_a_private_repository_with_the_token() {
        let fake = github(
            201,
            r#"{"full_name":"ana/Pancake-Skyscraper","html_url":"https://github.com/ana/Pancake-Skyscraper","clone_url":"https://github.com/ana/Pancake-Skyscraper.git"}"#,
        );
        let made = create_repo(&fake, "ghp_x", "Pancake Skyscraper", true).unwrap();
        assert_eq!(
            made.clone_url,
            "https://github.com/ana/Pancake-Skyscraper.git"
        );
        let seen = fake.seen.borrow();
        assert_eq!(seen[0].0, API);
        assert_eq!(seen[0].1.as_deref(), Some("ghp_x"));
        let sent: serde_json::Value = serde_json::from_str(&seen[0].2).unwrap();
        assert_eq!(sent["name"], "Pancake-Skyscraper");
        assert_eq!(sent["private"], true);
    }

    #[test]
    fn refusals_have_their_own_codes() {
        for (status, code) in [
            (401, "github_token_rejected"),
            (403, "github_forbidden"),
            (422, "repo_exists"),
            (500, "github_failed"),
        ] {
            assert_eq!(
                create_repo(&github(status, "{}"), "t", "x", true)
                    .unwrap_err()
                    .code,
                code
            );
        }
        // An address that is not GitHub's is refused, not configured as the remote.
        let odd = github(
            201,
            r#"{"full_name":"a/b","html_url":"https://evil.test/a/b","clone_url":"https://evil.test/a/b.git"}"#,
        );
        assert_eq!(
            create_repo(&odd, "t", "b", true).unwrap_err().code,
            "github_failed"
        );
    }
}
