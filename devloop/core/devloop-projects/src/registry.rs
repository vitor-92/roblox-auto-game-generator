//! The list of projects the app knows about, kept as JSON in the app's
//! data folder. Only paths and names: no code, no credentials.

use std::fs;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::error::{ProjectError, Result};

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct RegistryEntry {
    pub name: String,
    pub path: PathBuf,
    /// Seconds since the Unix epoch.
    pub added_at: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct Registry {
    version: u32,
    projects: Vec<RegistryEntry>,
}

impl Default for Registry {
    fn default() -> Self {
        Self {
            version: Self::VERSION,
            projects: Vec::new(),
        }
    }
}

impl Registry {
    const VERSION: u32 = 1;

    /// Reads the list; a missing file is an empty list.
    pub fn load(file: &Path) -> Result<Self> {
        match fs::read_to_string(file) {
            Ok(text) => Self::from_json(&text),
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => Ok(Self::default()),
            Err(error) => Err(error.into()),
        }
    }

    pub fn from_json(text: &str) -> Result<Self> {
        let registry: Self =
            serde_json::from_str(text).map_err(|e| ProjectError::BadRegistry(e.to_string()))?;
        if registry.version > Self::VERSION {
            return Err(ProjectError::BadRegistry(format!(
                "version {} is newer than this app",
                registry.version
            )));
        }
        Ok(registry)
    }

    pub fn to_json(&self) -> String {
        let current = Self {
            version: Self::VERSION,
            projects: self.projects.clone(),
        };
        serde_json::to_string_pretty(&current).unwrap_or_default()
    }

    /// Writes the list through a temporary file, so a crash never leaves
    /// half a file behind.
    pub fn save(&self, file: &Path) -> Result<()> {
        if let Some(dir) = file.parent() {
            fs::create_dir_all(dir)?;
        }
        let temp = file.with_extension("json.tmp");
        fs::write(&temp, self.to_json())?;
        fs::rename(&temp, file)?;
        Ok(())
    }

    pub fn entries(&self) -> &[RegistryEntry] {
        &self.projects
    }

    /// Adds a project or, if its path is already listed, updates the name.
    pub fn add(&mut self, entry: RegistryEntry) {
        match self.projects.iter_mut().find(|e| e.path == entry.path) {
            Some(existing) => existing.name = entry.name,
            None => self.projects.push(entry),
        }
    }

    /// Forgets a project (its folder is left untouched). True if it was listed.
    pub fn remove(&mut self, path: &Path) -> bool {
        let before = self.projects.len();
        self.projects.retain(|e| e.path != path);
        self.projects.len() != before
    }
}
