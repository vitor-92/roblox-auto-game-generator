//! Signing this computer in to PilotBlox's server.
//!
//! The device id and its refresh token live in the system vault (entry
//! `pilotblox-session`); the short access token lives only in memory and is
//! renewed when it is about to expire. Our server never sees the Open Cloud
//! key, and nothing here is written to a file or a log.

use std::sync::Mutex;
use std::time::{Duration, Instant};

use pilotblox_roblox::http::{Body, Method, Request, Transport};
use pilotblox_roblox::{SecretStore, Vault};
use serde::{Deserialize, Serialize};
use zeroize::Zeroizing;

use crate::backend::CommandError;

const SESSION_ENTRY: &str = "pilotblox-session";
/// Our server; `DEVLOOP_SERVER_URL` points the app elsewhere (a local server).
const DEFAULT_SERVER: &str = "https://api.pilotblox.com";

pub fn server_url() -> String {
    std::env::var("DEVLOOP_SERVER_URL")
        .ok()
        .filter(|u| {
            u.starts_with("https://")
                || u.starts_with("http://127.0.0.1")
                || u.starts_with("http://localhost")
        })
        .unwrap_or_else(|| DEFAULT_SERVER.to_owned())
}
/// Renew this long before the server's expiry.
const EARLY_RENEWAL: Duration = Duration::from_secs(60);

#[derive(Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct StoredSession {
    device_id: String,
    refresh_token: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Tokens {
    access_token: String,
    refresh_token: String,
    device_id: String,
    expires_in: u64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Device {
    pub id: String,
    pub name: String,
    pub created_at: String,
    pub last_seen_at: String,
}

/// What the account screen shows.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AccountStatus {
    pub signed_in: bool,
    pub email: Option<String>,
    pub device_id: Option<String>,
    pub devices: Vec<Device>,
}

impl AccountStatus {
    fn signed_out() -> Self {
        Self {
            signed_in: false,
            email: None,
            device_id: None,
            devices: Vec::new(),
        }
    }
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Me {
    email: String,
    device_id: String,
    devices: Vec<Device>,
}

pub struct Account {
    server: String,
    access: Mutex<Option<(Zeroizing<String>, Instant)>>,
    /// One renewal at a time: the refresh token changes on every use, so two
    /// renewals with the same one would sign the second out.
    renewing: Mutex<()>,
}

fn server_error(status: u16, body: &str) -> CommandError {
    // The server answers {error, message}; unknown shapes become "server".
    let parsed: Option<(String, String)> = serde_json::from_str::<serde_json::Value>(body)
        .ok()
        .and_then(|v| {
            Some((
                v.get("error")?.as_str()?.to_owned(),
                v.get("message")
                    .and_then(|m| m.as_str())
                    .unwrap_or_default()
                    .to_owned(),
            ))
        });
    match parsed {
        Some((code, message)) => CommandError::owned(code, message),
        None => CommandError::owned(
            "server".to_owned(),
            format!("PilotBlox's server answered {status}"),
        ),
    }
}

impl Account {
    pub fn new(server: impl Into<String>) -> Self {
        Self {
            server: server.into().trim_end_matches('/').to_owned(),
            access: Mutex::new(None),
            renewing: Mutex::new(()),
        }
    }

    fn call(
        &self,
        transport: &dyn Transport,
        method: Method,
        path: &str,
        body: Option<serde_json::Value>,
        bearer: Option<&str>,
    ) -> Result<serde_json::Value, CommandError> {
        let url = format!("{}{path}", self.server);
        let body = match body {
            Some(value) => Body::Json(value.to_string()),
            None => Body::Empty,
        };
        let response = transport
            .send(&Request {
                bearer,
                method,
                url: &url,
                api_key: None,
                body,
            })
            .map_err(|e| CommandError::owned("offline".to_owned(), e.to_string()))?;
        if !(200..300).contains(&response.status) {
            return Err(server_error(response.status, &response.body));
        }
        serde_json::from_str(&response.body)
            .map_err(|_| CommandError::owned("server".to_owned(), "unreadable answer".to_owned()))
    }

    fn keep<S: SecretStore>(&self, vault: &Vault<S>, tokens: Tokens) -> Result<(), CommandError> {
        let stored = serde_json::to_string(&StoredSession {
            device_id: tokens.device_id,
            refresh_token: tokens.refresh_token,
        })
        .map_err(|e| CommandError::owned("io".to_owned(), e.to_string()))?;
        vault.write_secret(SESSION_ENTRY, &stored)?;
        let expires =
            Instant::now() + Duration::from_secs(tokens.expires_in).saturating_sub(EARLY_RENEWAL);
        *self
            .access
            .lock()
            .map_err(|_| CommandError::owned("io".to_owned(), "lock".to_owned()))? =
            Some((Zeroizing::new(tokens.access_token), expires));
        Ok(())
    }

    /// Step 1: the server e-mails a code.
    pub fn start(&self, transport: &dyn Transport, email: &str) -> Result<(), CommandError> {
        self.call(
            transport,
            Method::Post,
            "/auth/start",
            Some(serde_json::json!({ "email": email })),
            None,
        )?;
        Ok(())
    }

    /// Step 2: the code signs this computer in.
    #[allow(clippy::too_many_arguments)]
    pub fn verify<S: SecretStore>(
        &self,
        transport: &dyn Transport,
        vault: &Vault<S>,
        email: &str,
        code: &str,
        device_name: &str,
        accept_terms: bool,
        install: Option<&str>,
    ) -> Result<AccountStatus, CommandError> {
        let answer = self.call(
            transport,
            Method::Post,
            "/auth/verify",
            Some(serde_json::json!({ "email": email, "code": code, "deviceName": device_name, "machine": machine_hash(), "acceptTerms": accept_terms, "install": install })),
            None,
        )?;
        let tokens: Tokens = serde_json::from_value(answer).map_err(|_| {
            CommandError::owned("server".to_owned(), "unreadable answer".to_owned())
        })?;
        self.keep(vault, tokens)?;
        self.status(transport, vault)
    }

    /// This computer's device id, from the vault (no network); `None` when signed out.
    pub fn device_id<S: SecretStore>(&self, vault: &Vault<S>) -> Option<String> {
        let stored = vault.read_secret(SESSION_ENTRY).ok()??;
        serde_json::from_str::<StoredSession>(&stored)
            .ok()
            .map(|s| s.device_id)
    }

    /// A valid access token, renewing it with the stored refresh token when
    /// needed. `None` when this computer is not signed in.
    pub fn access_token<S: SecretStore>(
        &self,
        transport: &dyn Transport,
        vault: &Vault<S>,
    ) -> Result<Option<Zeroizing<String>>, CommandError> {
        if let Some(token) = self.fresh_access()? {
            return Ok(Some(token));
        }
        // Calls that arrive together wait here; the first renews and the others use its token.
        let _renewing = self
            .renewing
            .lock()
            .map_err(|_| CommandError::owned("io".to_owned(), "lock".to_owned()))?;
        if let Some(token) = self.fresh_access()? {
            return Ok(Some(token));
        }
        // Twice at most: another copy of the app may have renewed the session in between.
        let mut tried: Option<String> = None;
        loop {
            let Some(stored) = vault.read_secret(SESSION_ENTRY)? else {
                return Ok(None);
            };
            let Ok(session) = serde_json::from_str::<StoredSession>(&stored) else {
                vault.forget_secret(SESSION_ENTRY)?;
                return Ok(None);
            };
            let renewed = self.call(
                transport,
                Method::Post,
                "/auth/refresh",
                Some(serde_json::json!({ "deviceId": session.device_id, "refreshToken": session.refresh_token })),
                None,
            );
            match renewed {
                Ok(answer) => {
                    let tokens: Tokens = serde_json::from_value(answer).map_err(|_| {
                        CommandError::owned("server".to_owned(), "unreadable answer".to_owned())
                    })?;
                    self.keep(vault, tokens)?;
                    return self.fresh_access();
                }
                Err(error) if error.code == "invalid_token" => {
                    // A token that changed in the vault since we read it was renewed by
                    // another copy of the app: try once more with the new one.
                    let now = vault.read_secret(SESSION_ENTRY)?;
                    if tried.is_none()
                        && now.as_ref().is_some_and(|n| n.as_str() != stored.as_str())
                    {
                        tried = Some(stored.to_string());
                        continue;
                    }
                    // The same session was refused: the server no longer knows this
                    // device (removed elsewhere). Signed out.
                    if now.as_ref().map(|n| n.as_str()) == Some(stored.as_str()) {
                        vault.forget_secret(SESSION_ENTRY)?;
                    }
                    return Ok(None);
                }
                Err(error) => return Err(error),
            }
        }
    }

    /// The access token kept in memory, while it is still good.
    fn fresh_access(&self) -> Result<Option<Zeroizing<String>>, CommandError> {
        Ok(self
            .access
            .lock()
            .map_err(|_| CommandError::owned("io".to_owned(), "lock".to_owned()))?
            .as_ref()
            .filter(|(_, until)| Instant::now() < *until)
            .map(|(token, _)| token.clone()))
    }

    pub fn status<S: SecretStore>(
        &self,
        transport: &dyn Transport,
        vault: &Vault<S>,
    ) -> Result<AccountStatus, CommandError> {
        let Some(token) = self.access_token(transport, vault)? else {
            return Ok(AccountStatus::signed_out());
        };
        let me: Me =
            serde_json::from_value(self.call(transport, Method::Get, "/me", None, Some(&token))?)
                .map_err(|_| {
                CommandError::owned("server".to_owned(), "unreadable answer".to_owned())
            })?;
        Ok(AccountStatus {
            signed_in: true,
            email: Some(me.email),
            device_id: Some(me.device_id),
            devices: me.devices,
        })
    }

    /// Removes another computer of this account.
    pub fn remove_device<S: SecretStore>(
        &self,
        transport: &dyn Transport,
        vault: &Vault<S>,
        device_id: &str,
    ) -> Result<AccountStatus, CommandError> {
        if !device_id.chars().all(|c| c.is_ascii_hexdigit() || c == '-') || device_id.len() != 36 {
            return Err(CommandError::owned(
                "not_found".to_owned(),
                "no such computer".to_owned(),
            ));
        }
        let token = self.access_token(transport, vault)?.ok_or_else(|| {
            CommandError::owned("signed_out".to_owned(), "sign in first".to_owned())
        })?;
        self.call(
            transport,
            Method::Delete,
            &format!("/devices/{device_id}"),
            None,
            Some(&token),
        )?;
        self.status(transport, vault)
    }

    /// A call to PilotBlox's server as this computer's account.
    pub fn authed<S: SecretStore>(
        &self,
        transport: &dyn Transport,
        vault: &Vault<S>,
        method: Method,
        path: &str,
        body: Option<serde_json::Value>,
    ) -> Result<serde_json::Value, CommandError> {
        let token = self.access_token(transport, vault)?.ok_or_else(|| {
            CommandError::owned("signed_out".to_owned(), "sign in first".to_owned())
        })?;
        self.call(transport, method, path, body, Some(&token))
    }

    /// Drops the access token kept in memory, so the next one is renewed.
    pub fn forget_access(&self) {
        if let Ok(mut access) = self.access.lock() {
            *access = None;
        }
    }

    /// Signs this computer out on the server (if reachable) and forgets the session.
    pub fn sign_out<S: SecretStore>(
        &self,
        transport: &dyn Transport,
        vault: &Vault<S>,
    ) -> Result<AccountStatus, CommandError> {
        if let Ok(Some(token)) = self.access_token(transport, vault) {
            let _ = self.call(transport, Method::Post, "/auth/logout", None, Some(&token));
        }
        *self
            .access
            .lock()
            .map_err(|_| CommandError::owned("io".to_owned(), "lock".to_owned()))? = None;
        vault.forget_secret(SESSION_ENTRY)?;
        Ok(AccountStatus::signed_out())
    }
}

/// The machine's own id: Windows `MachineGuid`, Linux `/etc/machine-id`.
/// Never sent as is: only `machine_hash` leaves the computer.
fn machine_id() -> Option<String> {
    if cfg!(windows) {
        let out = crate::studio::no_window(&mut std::process::Command::new("reg"))
            .args([
                "query",
                r"HKLM\SOFTWARE\Microsoft\Cryptography",
                "/v",
                "MachineGuid",
            ])
            .output()
            .ok()?;
        parse_machine_guid(&String::from_utf8_lossy(&out.stdout))
    } else {
        std::fs::read_to_string("/etc/machine-id")
            .ok()
            .map(|s| s.trim().to_owned())
            .filter(|s| !s.is_empty())
    }
}

/// The GUID in `reg query ... /v MachineGuid` output. Pure.
fn parse_machine_guid(output: &str) -> Option<String> {
    output
        .lines()
        .find(|l| l.contains("MachineGuid"))
        .and_then(|l| l.split_whitespace().last())
        .filter(|g| g.len() >= 32)
        .map(str::to_owned)
}

/// A hash of the machine's id, so the server can tell computers apart (the
/// free plan's ideas are counted per computer) without knowing the id.
pub(crate) fn machine_hash() -> Option<String> {
    machine_id().map(|id| hash_machine(&id))
}

fn hash_machine(id: &str) -> String {
    use sha2::{Digest, Sha256};
    Sha256::digest(format!("devloop-machine-v1:{}", id.to_lowercase()).as_bytes())
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect()
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use pilotblox_roblox::MemoryStore;
    use pilotblox_roblox::http::{HttpError, Response};

    use super::*;

    /// Method, path, bearer token and JSON body of one request.
    type Seen = (Method, String, Option<String>, String);

    /// A fake PilotBlox server: answers by path, records requests.
    struct FakeServer {
        seen: RefCell<Vec<Seen>>,
        refresh_ok: RefCell<bool>,
        refreshes: RefCell<u32>,
    }

    impl FakeServer {
        fn new() -> Self {
            Self {
                seen: RefCell::new(Vec::new()),
                refresh_ok: RefCell::new(true),
                refreshes: RefCell::new(0),
            }
        }
    }

    const DEVICE: &str = "11111111-2222-3333-4444-555555555555";

    impl Transport for FakeServer {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            let body = match &request.body {
                Body::Json(text) => text.clone(),
                _ => String::new(),
            };
            let path = request
                .url
                .trim_start_matches("https://devloop.test")
                .to_owned();
            self.seen.borrow_mut().push((
                request.method,
                path.clone(),
                request.bearer.map(str::to_owned),
                body,
            ));
            let tokens = |n: u32| {
                format!(
                    r#"{{"accessToken":"access-{n}","refreshToken":"refresh-{n}","deviceId":"{DEVICE}","expiresIn":900}}"#
                )
            };
            let (status, body) = match path.as_str() {
                "/auth/start" => (202, r#"{"ok":true}"#.to_owned()),
                "/auth/verify" => (200, tokens(0)),
                "/auth/refresh" if *self.refresh_ok.borrow() => {
                    *self.refreshes.borrow_mut() += 1;
                    (200, tokens(*self.refreshes.borrow()))
                }
                "/auth/refresh" => (
                    401,
                    r#"{"error":"invalid_token","message":"sign in again"}"#.to_owned(),
                ),
                "/me" => (
                    200,
                    format!(
                        r#"{{"email":"ana@x.io","deviceId":"{DEVICE}","devices":[{{"id":"{DEVICE}","name":"PC","createdAt":"t","lastSeenAt":"t"}}]}}"#
                    ),
                ),
                "/auth/logout" => (200, r#"{"ok":true}"#.to_owned()),
                p if p.starts_with("/devices/") => (200, r#"{"ok":true}"#.to_owned()),
                _ => (404, r#"{"error":"not_found","message":"nope"}"#.to_owned()),
            };
            Ok(Response { status, body })
        }
    }

    #[test]
    fn sign_in_keeps_only_the_refresh_token_in_the_vault() {
        let server = FakeServer::new();
        let vault = Vault::new(MemoryStore::default());
        let account = Account::new("https://devloop.test/");
        assert_eq!(
            account.status(&server, &vault).unwrap(),
            AccountStatus::signed_out()
        );

        account.start(&server, "ana@x.io").unwrap();
        let status = account
            .verify(&server, &vault, "ana@x.io", "123456", "PC", true, None)
            .unwrap();
        assert!(status.signed_in);
        assert_eq!(status.email.as_deref(), Some("ana@x.io"));
        let stored = vault.read_secret(SESSION_ENTRY).unwrap().unwrap();
        assert!(
            stored.contains("refresh-0") && !stored.contains("access-0"),
            "{}",
            stored.as_str()
        );
        // /me went out with the access token from memory.
        let seen = server.seen.borrow();
        assert_eq!(seen.last().unwrap().2.as_deref(), Some("access-0"));
    }

    #[test]
    fn a_new_process_renews_from_the_vault_and_a_removed_device_signs_out() {
        let server = FakeServer::new();
        let vault = Vault::new(MemoryStore::default());
        Account::new("https://devloop.test")
            .verify(&server, &vault, "ana@x.io", "123456", "PC", true, None)
            .unwrap();

        // Fresh Account (app restarted): no access token in memory yet.
        let restarted = Account::new("https://devloop.test");
        assert_eq!(
            restarted
                .access_token(&server, &vault)
                .unwrap()
                .unwrap()
                .as_str(),
            "access-1"
        );
        assert!(
            vault
                .read_secret(SESSION_ENTRY)
                .unwrap()
                .unwrap()
                .contains("refresh-1"),
            "rotated token stored"
        );
        // Cached in memory now: no second refresh.
        restarted.access_token(&server, &vault).unwrap();
        assert_eq!(*server.refreshes.borrow(), 1);

        *server.refresh_ok.borrow_mut() = false;
        let again = Account::new("https://devloop.test");
        assert!(again.access_token(&server, &vault).unwrap().is_none());
        assert!(
            vault.read_secret(SESSION_ENTRY).unwrap().is_none(),
            "dead session forgotten"
        );
    }

    /// A server that rotates the refresh token, while another copy of the app
    /// (sharing the vault) renews the session just before this one does.
    struct RacedServer<'a> {
        vault: &'a Vault<MemoryStore>,
        current: RefCell<String>,
        raced: RefCell<bool>,
    }

    impl Transport for RacedServer<'_> {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            let Body::Json(body) = &request.body else {
                return Ok(Response {
                    status: 404,
                    body: String::new(),
                });
            };
            // The other copy wins the race: it rotates the token and writes the new one.
            if !*self.raced.borrow() {
                *self.raced.borrow_mut() = true;
                *self.current.borrow_mut() = "refresh-other".to_owned();
                self.vault
                    .write_secret(
                        SESSION_ENTRY,
                        &format!(r#"{{"deviceId":"{DEVICE}","refreshToken":"refresh-other"}}"#),
                    )
                    .unwrap();
            }
            let sent: serde_json::Value = serde_json::from_str(body).unwrap();
            if sent["refreshToken"] != *self.current.borrow() {
                return Ok(Response {
                    status: 401,
                    body: r#"{"error":"invalid_token","message":"sign in again"}"#.to_owned(),
                });
            }
            *self.current.borrow_mut() = "refresh-mine".to_owned();
            Ok(Response {
                status: 200,
                body: format!(
                    r#"{{"accessToken":"access-mine","refreshToken":"refresh-mine","deviceId":"{DEVICE}","expiresIn":900}}"#
                ),
            })
        }
    }

    #[test]
    fn a_session_renewed_by_another_copy_of_the_app_is_not_signed_out() {
        let vault = Vault::new(MemoryStore::default());
        vault
            .write_secret(
                SESSION_ENTRY,
                &format!(r#"{{"deviceId":"{DEVICE}","refreshToken":"refresh-0"}}"#),
            )
            .unwrap();
        let server = RacedServer {
            vault: &vault,
            current: RefCell::new("refresh-0".to_owned()),
            raced: RefCell::new(false),
        };
        let account = Account::new("https://devloop.test");
        // refresh-0 is refused (the other copy used it), the vault has a newer one: use it.
        assert_eq!(
            account
                .access_token(&server, &vault)
                .unwrap()
                .unwrap()
                .as_str(),
            "access-mine"
        );
        assert!(
            vault
                .read_secret(SESSION_ENTRY)
                .unwrap()
                .unwrap()
                .contains("refresh-mine"),
            "still signed in, with the newest token"
        );
    }

    #[test]
    fn sign_out_and_remove_device() {
        let server = FakeServer::new();
        let vault = Vault::new(MemoryStore::default());
        let account = Account::new("https://devloop.test");
        account
            .verify(&server, &vault, "ana@x.io", "123456", "PC", true, None)
            .unwrap();
        assert_eq!(
            account
                .remove_device(&server, &vault, "../etc")
                .unwrap_err()
                .code,
            "not_found"
        );
        account.remove_device(&server, &vault, DEVICE).unwrap();
        assert!(
            server
                .seen
                .borrow()
                .iter()
                .any(|(m, p, _, _)| *m == Method::Delete && p == &format!("/devices/{DEVICE}"))
        );
        assert_eq!(
            account.sign_out(&server, &vault).unwrap(),
            AccountStatus::signed_out()
        );
        assert!(
            server
                .seen
                .borrow()
                .iter()
                .any(|(_, p, _, _)| p == "/auth/logout")
        );
        assert!(vault.read_secret(SESSION_ENTRY).unwrap().is_none());
    }

    #[test]
    fn server_errors_keep_their_code() {
        let error = server_error(409, r#"{"error":"device_limit","message":"remove one"}"#);
        assert_eq!(
            (error.code.as_str(), error.message.as_str()),
            ("device_limit", "remove one")
        );
        assert_eq!(server_error(502, "<html>").code, "server");
    }

    #[test]
    fn the_machine_id_is_read_from_reg_output_and_only_its_hash_is_sent() {
        let out = "\r\nHKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Cryptography\r\n    MachineGuid    REG_SZ    3f2504e0-4f89-11d3-9a0c-0305e82c3301\r\n\r\n";
        assert_eq!(
            parse_machine_guid(out).as_deref(),
            Some("3f2504e0-4f89-11d3-9a0c-0305e82c3301")
        );
        assert_eq!(parse_machine_guid("ERROR: not found"), None);
        let hash = hash_machine("3F2504E0-4F89-11D3-9A0C-0305E82C3301");
        assert_eq!(hash.len(), 64);
        assert_eq!(hash, hash_machine("3f2504e0-4f89-11d3-9a0c-0305e82c3301"));
        assert!(!hash.contains("3f2504e0"));
        // This computer has one (Windows or Linux).
        assert!(machine_hash().is_some_and(|h| h.len() == 64));
    }
}
