//! The Roblox login window (decision 14): the creator signs in on Roblox's own
//! page inside an app window, and the app keeps the session in the system
//! vault. The creator never sees or copies the cookie.
//!
//! The window is private (incognito): nothing it loads is written to disk,
//! and closing it throws its cookies away. It only navigates inside
//! roblox.com, and remote pages have no access to the app's commands (the
//! capabilities name only the main window, and Tauri refuses commands from
//! remote origins without a remote capability).

use std::time::{Duration, Instant};

use tauri::{AppHandle, Manager, Url, WebviewUrl, WebviewWindowBuilder};

use crate::backend::CommandError;

pub const LABEL: &str = "roblox-login";
const LOGIN_URL: &str = "https://www.roblox.com/login";
/// How long the window waits for the creator to sign in.
const LIMIT: Duration = Duration::from_secs(15 * 60);

/// Top-level navigation stays on Roblox's HTTPS pages.
pub fn allowed(url: &Url) -> bool {
    url.scheme() == "https"
        && url
            .host_str()
            .is_some_and(|host| host == "roblox.com" || host.ends_with(".roblox.com"))
}

/// Opens the window (or brings it forward) and waits until Roblox sets the
/// session cookie, the creator closes the window, or the time runs out.
/// Blocking: run it off the main thread (reading the window's cookies from the
/// main thread would deadlock).
pub fn catch_session(app: &AppHandle) -> Result<pilotblox_roblox::RobloxSession, CommandError> {
    if let Some(window) = app.get_webview_window(LABEL) {
        let _ = window.set_focus();
        return Err(CommandError::new(
            "login_open",
            "the Roblox login window is already open",
        ));
    }
    let start = Url::parse(LOGIN_URL).map_err(|e| CommandError::new("login_failed", e))?;
    let window = WebviewWindowBuilder::new(app, LABEL, WebviewUrl::External(start))
        .title("Roblox")
        .inner_size(480.0, 760.0)
        .incognito(true)
        .on_navigation(allowed)
        .build()
        .map_err(|e| CommandError::new("login_failed", e))?;
    let cookie_url =
        Url::parse("https://www.roblox.com/").map_err(|e| CommandError::new("login_failed", e))?;
    let began = Instant::now();
    loop {
        std::thread::sleep(Duration::from_millis(800));
        if app.get_webview_window(LABEL).is_none() {
            return Err(CommandError::new(
                "login_cancelled",
                "the Roblox login window was closed",
            ));
        }
        if began.elapsed() > LIMIT {
            let _ = window.close();
            return Err(CommandError::new(
                "login_cancelled",
                "the sign-in took too long",
            ));
        }
        let Ok(cookies) = window.cookies_for_url(cookie_url.clone()) else {
            continue;
        };
        let found = cookies
            .iter()
            .find(|c| c.name() == pilotblox_roblox::session::COOKIE_NAME)
            .and_then(|c| pilotblox_roblox::RobloxSession::parse(c.value()).ok());
        if let Some(session) = found {
            let _ = window.close();
            return Ok(session);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_roblox_https_pages_open() {
        for ok in [
            "https://www.roblox.com/login",
            "https://roblox.com/home",
            "https://auth.roblox.com/x",
        ] {
            assert!(allowed(&Url::parse(ok).expect("url")), "{ok}");
        }
        for bad in [
            "http://www.roblox.com/login",
            "https://roblox.com.evil.net/",
            "https://evilroblox.com/",
            "https://www.google.com/?q=roblox.com",
            "file:///C:/x",
        ] {
            assert!(!allowed(&Url::parse(bad).expect("url")), "{bad}");
        }
    }
}
