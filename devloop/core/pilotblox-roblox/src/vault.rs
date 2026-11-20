//! The Open Cloud key in the system vault.
//!
//! The key is wrapped in [`OpenCloudKey`]: no `Display`, no `Serialize`, a
//! `Debug` that hides it, and its memory is wiped on drop. Errors never
//! carry the key or what the vault returned.

use std::collections::HashMap;
use std::fmt;
use std::sync::Mutex;

use zeroize::Zeroizing;

/// Service name under which PilotBlox's entries appear in the system vault.
pub const SERVICE: &str = "PilotBlox";
/// Entry name of the Open Cloud key.
const OPEN_CLOUD_ENTRY: &str = "roblox-open-cloud-key";

#[derive(Debug, PartialEq, Eq, thiserror::Error)]
pub enum VaultError {
    #[error("that does not look like an Open Cloud API key")]
    InvalidKey,
    #[error("the system vault is not available: {0}")]
    Unavailable(String),
    #[error("the system vault refused the operation: {0}")]
    Store(String),
}

pub type Result<T> = std::result::Result<T, VaultError>;

/// A Roblox Open Cloud API key. Never printed, never serialized.
pub struct OpenCloudKey(Zeroizing<String>);

impl OpenCloudKey {
    /// Checks the shape of a pasted key (trimmed): 20 to 4096 printable
    /// ASCII characters without spaces. Whether it works is F1.3's job.
    pub fn parse(text: &str) -> Result<Self> {
        let key = text.trim();
        let printable = key.bytes().all(|b| b.is_ascii_graphic());
        if !(20..=4096).contains(&key.len()) || !printable {
            return Err(VaultError::InvalidKey);
        }
        Ok(Self(Zeroizing::new(key.to_owned())))
    }

    /// The key itself, only for the `x-api-key` header of an Open Cloud call.
    pub fn expose(&self) -> &str {
        &self.0
    }

    /// Last 4 characters, to tell keys apart on screen.
    pub fn hint(&self) -> String {
        let tail: String = self
            .0
            .chars()
            .rev()
            .take(4)
            .collect::<Vec<_>>()
            .into_iter()
            .rev()
            .collect();
        format!("…{tail}")
    }
}

impl fmt::Debug for OpenCloudKey {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("OpenCloudKey(hidden)")
    }
}

/// Where secrets are kept. [`SystemStore`] in the app, [`MemoryStore`] in tests.
pub trait SecretStore {
    fn get(&self, entry: &str) -> Result<Option<Zeroizing<String>>>;
    fn set(&self, entry: &str, value: &str) -> Result<()>;
    /// True if there was something to delete.
    fn delete(&self, entry: &str) -> Result<bool>;
}

/// The operating system's vault, under one service name.
pub struct SystemStore {
    service: String,
}

impl SystemStore {
    pub fn new() -> Self {
        Self::with_service(SERVICE)
    }

    /// A separate service name (tests use a unique one).
    pub fn with_service(service: &str) -> Self {
        Self {
            service: service.to_owned(),
        }
    }

    fn entry(&self, entry: &str) -> Result<keyring::Entry> {
        keyring::Entry::new(&self.service, entry).map_err(map_error)
    }
}

impl Default for SystemStore {
    fn default() -> Self {
        Self::new()
    }
}

/// Keyring errors without anything they may have read from the vault.
fn map_error(error: keyring::Error) -> VaultError {
    match error {
        keyring::Error::NoStorageAccess(_) | keyring::Error::PlatformFailure(_) => {
            VaultError::Unavailable("the vault could not be reached".to_owned())
        }
        keyring::Error::BadEncoding(_) => {
            VaultError::Store("the stored value is not text".to_owned())
        }
        keyring::Error::TooLong(field, _) => VaultError::Store(format!("{field} is too long")),
        keyring::Error::Invalid(field, _) => VaultError::Store(format!("{field} is invalid")),
        keyring::Error::Ambiguous(_) => VaultError::Store("more than one entry matches".to_owned()),
        _ => VaultError::Store("unexpected vault error".to_owned()),
    }
}

impl SecretStore for SystemStore {
    fn get(&self, entry: &str) -> Result<Option<Zeroizing<String>>> {
        match self.entry(entry)?.get_password() {
            Ok(value) => Ok(Some(Zeroizing::new(value))),
            Err(keyring::Error::NoEntry) => Ok(None),
            Err(error) => Err(map_error(error)),
        }
    }

    fn set(&self, entry: &str, value: &str) -> Result<()> {
        self.entry(entry)?.set_password(value).map_err(map_error)
    }

    fn delete(&self, entry: &str) -> Result<bool> {
        match self.entry(entry)?.delete_credential() {
            Ok(()) => Ok(true),
            Err(keyring::Error::NoEntry) => Ok(false),
            Err(error) => Err(map_error(error)),
        }
    }
}

/// In-memory store for tests and previews.
#[derive(Default)]
pub struct MemoryStore(Mutex<HashMap<String, Zeroizing<String>>>);

impl SecretStore for MemoryStore {
    fn get(&self, entry: &str) -> Result<Option<Zeroizing<String>>> {
        let map = self
            .0
            .lock()
            .map_err(|_| VaultError::Store("lock poisoned".to_owned()))?;
        Ok(map.get(entry).cloned())
    }

    fn set(&self, entry: &str, value: &str) -> Result<()> {
        let mut map = self
            .0
            .lock()
            .map_err(|_| VaultError::Store("lock poisoned".to_owned()))?;
        map.insert(entry.to_owned(), Zeroizing::new(value.to_owned()));
        Ok(())
    }

    fn delete(&self, entry: &str) -> Result<bool> {
        let mut map = self
            .0
            .lock()
            .map_err(|_| VaultError::Store("lock poisoned".to_owned()))?;
        Ok(map.remove(entry).is_some())
    }
}

/// The app's view of the vault.
pub struct Vault<S: SecretStore> {
    store: S,
}

impl<S: SecretStore> Vault<S> {
    pub fn new(store: S) -> Self {
        Self { store }
    }

    /// Checks the key's shape and stores it, replacing any previous key.
    pub fn save_open_cloud_key(&self, pasted: &str) -> Result<OpenCloudKey> {
        let key = OpenCloudKey::parse(pasted)?;
        self.store.set(OPEN_CLOUD_ENTRY, key.expose())?;
        Ok(key)
    }

    /// The stored key, if any. A stored value that no longer parses counts
    /// as no key, so the screen asks for a new one.
    pub fn open_cloud_key(&self) -> Result<Option<OpenCloudKey>> {
        Ok(self
            .store
            .get(OPEN_CLOUD_ENTRY)?
            .and_then(|value| OpenCloudKey::parse(&value).ok()))
    }

    /// Another secret of the app (the PilotBlox session), by entry name.
    /// Entry names other than the Open Cloud key's only.
    pub fn read_secret(&self, entry: &str) -> Result<Option<Zeroizing<String>>> {
        debug_assert_ne!(entry, OPEN_CLOUD_ENTRY);
        self.store.get(entry)
    }

    pub fn write_secret(&self, entry: &str, value: &str) -> Result<()> {
        debug_assert_ne!(entry, OPEN_CLOUD_ENTRY);
        self.store.set(entry, value)
    }

    pub fn forget_secret(&self, entry: &str) -> Result<bool> {
        debug_assert_ne!(entry, OPEN_CLOUD_ENTRY);
        self.store.delete(entry)
    }

    pub fn forget_open_cloud_key(&self) -> Result<bool> {
        self.store.delete(OPEN_CLOUD_ENTRY)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const KEY: &str = "abcDEF0123456789+/=xyzSECRETTAIL";

    #[test]
    fn parse_accepts_keys_and_rejects_junk() {
        assert!(OpenCloudKey::parse(&format!("  {KEY}\n")).is_ok());
        for bad in [
            "",
            "short",
            "has space inside the key value",
            "tab\tinside-the-key-value-xx",
            &"x".repeat(4097),
            "ção-não-ascii-0123456789",
        ] {
            assert_eq!(
                OpenCloudKey::parse(bad).err(),
                Some(VaultError::InvalidKey),
                "{bad:?}"
            );
        }
    }

    #[test]
    fn key_never_shows_up_in_debug_output() {
        let key = OpenCloudKey::parse(KEY).unwrap();
        let shown = format!("{key:?} {:?}", Some(&key));
        assert!(!shown.contains("SECRET"), "{shown}");
        assert_eq!(key.hint(), "…TAIL");
        assert_eq!(key.expose(), KEY);
    }

    #[test]
    fn vault_save_read_replace_forget() {
        let vault = Vault::new(MemoryStore::default());
        assert!(vault.open_cloud_key().unwrap().is_none());
        assert_eq!(
            vault.save_open_cloud_key("bad").err(),
            Some(VaultError::InvalidKey)
        );
        assert!(
            vault.open_cloud_key().unwrap().is_none(),
            "invalid key is not stored"
        );

        vault.save_open_cloud_key(KEY).unwrap();
        assert_eq!(vault.open_cloud_key().unwrap().unwrap().expose(), KEY);
        vault
            .save_open_cloud_key("another-key-0123456789-abcdef")
            .unwrap();
        assert_eq!(vault.open_cloud_key().unwrap().unwrap().hint(), "…cdef");

        assert!(vault.forget_open_cloud_key().unwrap());
        assert!(!vault.forget_open_cloud_key().unwrap());
        assert!(vault.open_cloud_key().unwrap().is_none());
    }

    #[test]
    fn errors_never_carry_vault_contents() {
        let error = map_error(keyring::Error::BadEncoding(KEY.as_bytes().to_vec()));
        assert!(!error.to_string().contains("SECRET"));
        assert!(!format!("{error:?}").contains("SECRET"));
    }
}
