//! Per-project settings kept in `pilotblox.json` at the project root: which
//! Roblox experience and place the game publishes to, and the idea it came
//! from. No secrets: the file is part of the project and goes into its git
//! history, so the game keeps these links when it is renamed or moved.

use std::fs;
use std::path::Path;

use serde::{Deserialize, Serialize};

use crate::error::{ProjectError, Result};

pub const SETTINGS_FILE: &str = "pilotblox.json";

#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ProjectSettings {
    pub universe_id: Option<u64>,
    pub place_id: Option<u64>,
    /// The most the creator lets an ad campaign of this game spend a day, in
    /// US cents (F5.7). Missing means zero: no campaign can be created.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub ads_daily_ceiling_cents: Option<u32>,
    /// The PilotBlox idea this game was made from (its id on the server).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub idea_id: Option<String>,
}

/// An idea id as the server gives them (a UUID): hex digits and dashes.
pub fn valid_idea_id(id: &str) -> bool {
    (8..=64).contains(&id.len()) && id.chars().all(|c| c.is_ascii_hexdigit() || c == '-')
}

impl ProjectSettings {
    /// Reads `pilotblox.json`; a missing file means nothing set yet.
    pub fn load(root: &Path) -> Result<Self> {
        match fs::read_to_string(root.join(SETTINGS_FILE)) {
            Ok(text) => {
                serde_json::from_str(&text).map_err(|e| ProjectError::BadSettings(e.to_string()))
            }
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => Ok(Self::default()),
            Err(error) => Err(error.into()),
        }
    }

    pub fn save(&self, root: &Path) -> Result<()> {
        let text = serde_json::to_string_pretty(self)
            .map_err(|e| ProjectError::BadSettings(e.to_string()))?;
        fs::write(root.join(SETTINGS_FILE), format!("{text}\n"))?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn round_trip_and_defaults() {
        let dir = tempfile::TempDir::new().unwrap();
        assert_eq!(
            ProjectSettings::load(dir.path()).unwrap(),
            ProjectSettings::default()
        );
        let set = ProjectSettings {
            universe_id: Some(10),
            place_id: Some(20),
            ads_daily_ceiling_cents: None,
            idea_id: None,
        };
        set.save(dir.path()).unwrap();
        assert_eq!(ProjectSettings::load(dir.path()).unwrap(), set);
        let text = fs::read_to_string(dir.path().join(SETTINGS_FILE)).unwrap();
        assert!(text.contains("\"universeId\": 10"), "{text}");
        // The idea link is kept, and an older file without it still reads.
        let linked = ProjectSettings {
            idea_id: Some("6f1c2d3e-0000-4000-8000-000000000001".into()),
            ..set.clone()
        };
        linked.save(dir.path()).unwrap();
        assert_eq!(ProjectSettings::load(dir.path()).unwrap(), linked);
        assert!(valid_idea_id("6f1c2d3e-0000-4000-8000-000000000001"));
        assert!(!valid_idea_id("../etc"));
        assert!(!valid_idea_id("abc"));
        fs::write(dir.path().join(SETTINGS_FILE), "{ nope").unwrap();
        assert!(matches!(
            ProjectSettings::load(dir.path()),
            Err(ProjectError::BadSettings(_))
        ));
    }
}
