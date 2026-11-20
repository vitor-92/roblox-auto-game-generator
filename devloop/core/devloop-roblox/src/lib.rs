//! The Roblox side of the DevLoop core. The creator's Open Cloud key lives
//! only in the system vault on their machine ([`vault`]); it never goes to
//! our server, to a file or to a log.

pub mod vault;

pub use vault::{MemoryStore, OpenCloudKey, SecretStore, SystemStore, Vault, VaultError};
