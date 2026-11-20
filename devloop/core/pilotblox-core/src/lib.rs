//! PilotBlox core.
//!
//! Everything here runs on the creator's machine, so nothing of value
//! (prompts, skills, criteria, decision rules) may ever live in this crate:
//! it only executes what the server asks, inside the project folder.

pub mod project;
pub mod tools;

use serde::Serialize;
use thiserror::Error;

/// Errors raised by the core. Every module adds its own variants here.
#[derive(Debug, Error)]
pub enum CoreError {
    #[error("invalid input: {0}")]
    InvalidInput(String),
}

/// Version information shown by the app and sent to the server on connect.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct CoreInfo {
    pub name: &'static str,
    pub version: &'static str,
}

/// The core's own name and version, from Cargo metadata.
pub fn info() -> CoreInfo {
    CoreInfo {
        name: env!("CARGO_PKG_NAME"),
        version: env!("CARGO_PKG_VERSION"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn info_comes_from_cargo_metadata() {
        let info = info();
        assert_eq!(info.name, "pilotblox-core");
        assert!(!info.version.is_empty());
    }

    #[test]
    fn errors_have_readable_messages() {
        let err = CoreError::InvalidInput("empty path".into());
        assert_eq!(err.to_string(), "invalid input: empty path");
    }
}
