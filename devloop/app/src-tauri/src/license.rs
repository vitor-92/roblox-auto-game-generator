//! License tokens (F4.6).
//!
//! The server signs, with Ed25519, what the account's plan unlocks on this
//! device; this checks the signature with the public key built into the app,
//! so the app keeps working for 7 days without internet. Without a valid
//! license with the agent, the app is a reader: history and files stay, the
//! agent, dashboards and Roblox actions do not. Git and files are never locked.
//!
//! The token is `base64url(payload).base64url(signature)`; the payload is the
//! JSON the server signed (`server/src/license.ts`).

use ring::signature::{ED25519, UnparsedPublicKey};
use serde::{Deserialize, Serialize};

/// Our server's public key (derived on the server from its auth secret).
pub const PRODUCTION_PUBLIC_KEY: &str = "kW6E+ecnejF5P9CwaTymSxWkAgZglLRLHdAjUC+sLrM=";
/// Tokens issued more than this far in the future are refused (a clock set back).
const CLOCK_SKEW_S: u64 = 86_400;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct License {
    pub v: u8,
    pub acc: String,
    pub dev: String,
    pub mach: Option<String>,
    pub plan: String,
    pub features: Vec<String>,
    pub iat: u64,
    pub exp: u64,
}

impl License {
    pub fn has(&self, feature: &str) -> bool {
        self.features.iter().any(|f| f == feature)
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LicenseError {
    Malformed,
    BadSignature,
    Expired,
    OtherDevice,
    OtherMachine,
    FromFuture,
}

/// Decodes base64url without padding (also accepts standard base64 and padding).
pub fn decode_base64(text: &str) -> Option<Vec<u8>> {
    let mut out = Vec::with_capacity(text.len() * 3 / 4);
    let mut buffer = 0u32;
    let mut bits = 0u8;
    for c in text.trim_end_matches('=').bytes() {
        let value = match c {
            b'A'..=b'Z' => c - b'A',
            b'a'..=b'z' => c - b'a' + 26,
            b'0'..=b'9' => c - b'0' + 52,
            b'-' | b'+' => 62,
            b'_' | b'/' => 63,
            _ => return None,
        };
        buffer = (buffer << 6) | u32::from(value);
        bits += 6;
        if bits >= 8 {
            bits -= 8;
            out.push(((buffer >> bits) & 0xff) as u8);
        }
    }
    Some(out)
}

/// The key this app trusts: the production one, or (only in development
/// builds pointing at another server) `DEVLOOP_LICENSE_PUBLIC_KEY`. Release
/// builds ignore the override, so a local user cannot forge a license (F5.11).
pub fn public_key() -> Vec<u8> {
    let dev = cfg!(debug_assertions) && std::env::var("DEVLOOP_SERVER_URL").is_ok();
    let chosen = dev
        .then(|| std::env::var("DEVLOOP_LICENSE_PUBLIC_KEY").ok())
        .flatten()
        .unwrap_or_else(|| PRODUCTION_PUBLIC_KEY.to_owned());
    decode_base64(&chosen).unwrap_or_default()
}

/// Checks a token: signature, this device, this computer, not expired at `now`.
pub fn verify(
    token: &str,
    public_key: &[u8],
    device_id: &str,
    machine: Option<&str>,
    now: u64,
) -> Result<License, LicenseError> {
    let mut parts = token.split('.');
    let (Some(body), Some(signature), None) = (parts.next(), parts.next(), parts.next()) else {
        return Err(LicenseError::Malformed);
    };
    let signature = decode_base64(signature).ok_or(LicenseError::Malformed)?;
    UnparsedPublicKey::new(&ED25519, public_key)
        .verify(body.as_bytes(), &signature)
        .map_err(|_| LicenseError::BadSignature)?;
    let payload = decode_base64(body).ok_or(LicenseError::Malformed)?;
    let license: License = serde_json::from_slice(&payload).map_err(|_| LicenseError::Malformed)?;
    if license.v != 1 {
        return Err(LicenseError::Malformed);
    }
    if license.dev != device_id {
        return Err(LicenseError::OtherDevice);
    }
    if let (Some(signed), Some(here)) = (license.mach.as_deref(), machine)
        && signed != here
    {
        return Err(LicenseError::OtherMachine);
    }
    if license.iat > now.saturating_add(CLOCK_SKEW_S) {
        return Err(LicenseError::FromFuture);
    }
    if now >= license.exp {
        return Err(LicenseError::Expired);
    }
    Ok(license)
}

#[cfg(test)]
mod tests {
    use super::*;

    // The vector from `server/src/license.test.ts` (seed of 32 bytes of 7).
    const KEY: &str = "6kpsY+KcUgq+9VB7Ey7F+ZVHdq6+vnuSQh7qaRRG0iw=";
    const TOKEN: &str = "eyJ2IjoxLCJhY2MiOiIxMTExMTExMS0xMTExLTExMTEtMTExMS0xMTExMTExMTExMTEiLCJkZXYiOiIyMjIyMjIyMi0yMjIyLTIyMjItMjIyMi0yMjIyMjIyMjIyMjIiLCJtYWNoIjoiYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYSIsInBsYW4iOiJjcmVhdG9yIiwiZmVhdHVyZXMiOlsiYWdlbnQiLCJ0ZWxlbWV0cnkiXSwiaWF0IjoxNzkwMDAwMDAwLCJleHAiOjE3OTA2MDQ4MDB9.C44LA7NY6R-weHJzLGJUn-K1OVEPSaDKAGlsnObuzSbO50fts3zI_LqYhyCYMrWCAKhcpua0KhqsopoB1iJtAw";
    const DEVICE: &str = "22222222-2222-2222-2222-222222222222";
    const IAT: u64 = 1_790_000_000;

    fn key() -> Vec<u8> {
        decode_base64(KEY).unwrap()
    }

    #[test]
    fn accepts_the_servers_token_on_its_device() {
        let machine = "a".repeat(64);
        let license = verify(TOKEN, &key(), DEVICE, Some(&machine), IAT + 60).unwrap();
        assert_eq!(license.plan, "creator");
        assert!(license.has("agent"));
        assert!(!license.has("autonomy"));
        // Six days later, offline: still valid.
        assert!(verify(TOKEN, &key(), DEVICE, None, IAT + 6 * 86_400).is_ok());
    }

    #[test]
    fn refuses_expired_tampered_and_other_device() {
        let k = key();
        assert_eq!(
            verify(TOKEN, &k, DEVICE, None, IAT + 7 * 86_400),
            Err(LicenseError::Expired)
        );
        assert_eq!(
            verify(TOKEN, &k, "33333333-3333-3333-3333-333333333333", None, IAT),
            Err(LicenseError::OtherDevice)
        );
        assert_eq!(
            verify(TOKEN, &k, DEVICE, Some(&"b".repeat(64)), IAT),
            Err(LicenseError::OtherMachine)
        );
        // A clock set far back before the token was issued.
        assert_eq!(
            verify(TOKEN, &k, DEVICE, None, IAT - 3 * 86_400),
            Err(LicenseError::FromFuture)
        );
        // The payload changed to another plan, same signature.
        let (body, signature) = TOKEN.split_once('.').unwrap();
        let payload = String::from_utf8(decode_base64(body).unwrap()).unwrap();
        let forged = payload.replace("creator", "studio");
        let forged_body = encode_for_test(forged.as_bytes());
        assert_eq!(
            verify(&format!("{forged_body}.{signature}"), &k, DEVICE, None, IAT),
            Err(LicenseError::BadSignature)
        );
        // Another key, a broken signature, junk.
        let mut other = k.clone();
        other[0] ^= 1;
        assert_eq!(
            verify(TOKEN, &other, DEVICE, None, IAT),
            Err(LicenseError::BadSignature)
        );
        assert_eq!(
            verify(&format!("{body}.AAAA"), &k, DEVICE, None, IAT),
            Err(LicenseError::BadSignature)
        );
        assert_eq!(
            verify("nope", &k, DEVICE, None, IAT),
            Err(LicenseError::Malformed)
        );
        assert_eq!(
            verify(&format!("{TOKEN}.x"), &k, DEVICE, None, IAT),
            Err(LicenseError::Malformed)
        );
        assert_eq!(
            verify("a!b.c", &k, DEVICE, None, IAT),
            Err(LicenseError::BadSignature)
        );
    }

    #[test]
    fn base64_both_alphabets() {
        assert_eq!(decode_base64("aGk").unwrap(), b"hi");
        assert_eq!(decode_base64("aGk=").unwrap(), b"hi");
        assert_eq!(decode_base64("-_8").unwrap(), [0xfb, 0xff]);
        assert_eq!(decode_base64("+/8").unwrap(), [0xfb, 0xff]);
        assert!(decode_base64("a b").is_none());
        assert_eq!(public_key().len(), 32);
    }

    fn encode_for_test(data: &[u8]) -> String {
        const ALPHABET: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
        let mut out = String::new();
        for chunk in data.chunks(3) {
            let n = chunk
                .iter()
                .enumerate()
                .fold(0u32, |acc, (i, b)| acc | (u32::from(*b) << (16 - 8 * i)));
            for i in 0..=chunk.len() {
                out.push(ALPHABET[((n >> (18 - 6 * i)) & 63) as usize] as char);
            }
        }
        out
    }
}
