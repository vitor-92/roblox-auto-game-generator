// Writes to the real system vault (Credential Manager, Keychain, Secret
// Service) under a throwaway service name and deletes it again. Ignored by
// default because CI machines and containers have no vault:
//
//   cargo test -p pilotblox-roblox --test system_vault -- --ignored
#![allow(clippy::unwrap_used)]

use std::time::{SystemTime, UNIX_EPOCH};

use pilotblox_roblox::{SystemStore, Vault};

#[test]
#[ignore = "touches the real system vault"]
fn round_trip_through_the_system_vault() {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let service = format!("PilotBlox-test-{nanos}");
    let vault = Vault::new(SystemStore::with_service(&service));
    let key = format!("test-key-{nanos}-not-a-real-key");

    assert!(vault.open_cloud_key().unwrap().is_none());
    vault.save_open_cloud_key(&key).unwrap();
    // A fresh handle reads it back: it is in the vault, not in memory.
    let again = Vault::new(SystemStore::with_service(&service));
    assert_eq!(again.open_cloud_key().unwrap().unwrap().expose(), key);
    assert!(again.forget_open_cloud_key().unwrap());
    assert!(vault.open_cloud_key().unwrap().is_none());
}
