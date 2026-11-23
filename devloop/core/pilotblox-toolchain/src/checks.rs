//! The checks the agent and the interface run on a project, each returning
//! a structured [`StepReport`] instead of raw console text: build (Rojo),
//! format (StyLua, in process), lint (selene, in process, see [`crate::lint`])
//! and tests (Lune, in a child process).

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use serde::Serialize;

use crate::{ToolchainError, build, run_luau_isolated};

/// Console output kept per step, from the end (where failures are).
pub const MAX_OUTPUT_BYTES: usize = 16 * 1024;
/// The test entry point a project may have.
pub const TEST_SCRIPT: &str = "tests/run.luau";

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum StepKind {
    Build,
    Format,
    Lint,
    Test,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Severity {
    Error,
    Warning,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Outcome {
    Passed,
    Failed,
    /// Nothing to do (no tests, no Luau files).
    Skipped,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Diagnostic {
    pub severity: Severity,
    /// Path relative to the project, with `/`.
    pub file: Option<String>,
    pub line: Option<u32>,
    pub message: String,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct StepReport {
    pub kind: StepKind,
    pub outcome: Outcome,
    pub millis: u64,
    /// One line in English ("3 of 9 files need attention", "125 passed, 0 failed"),
    /// for the agent and logs.
    pub summary: String,
    /// The same line as a message code and its values, so the app shows it in
    /// the creator's language (`check.summary.<code>`).
    pub code: &'static str,
    pub params: BTreeMap<&'static str, String>,
    pub diagnostics: Vec<Diagnostic>,
    /// End of the console output, cut at [`MAX_OUTPUT_BYTES`].
    pub output: String,
}

/// A summary line: its message code, its values and the English text.
pub(crate) struct Said {
    code: &'static str,
    params: BTreeMap<&'static str, String>,
    english: String,
}

pub(crate) fn said<const N: usize>(
    code: &'static str,
    params: [(&'static str, String); N],
    english: String,
) -> Said {
    Said {
        code,
        params: params.into_iter().collect(),
        english,
    }
}

pub(crate) fn report(kind: StepKind, started: Instant, outcome: Outcome, said: Said) -> StepReport {
    StepReport {
        kind,
        outcome,
        millis: u64::try_from(started.elapsed().as_millis()).unwrap_or(u64::MAX),
        summary: said.english,
        code: said.code,
        params: said.params,
        diagnostics: Vec::new(),
        output: String::new(),
    }
}

/// The last `max` bytes of `text`, on a character boundary.
fn tail(text: &str, max: usize) -> String {
    if text.len() <= max {
        return text.to_owned();
    }
    let mut start = text.len() - max;
    while !text.is_char_boundary(start) {
        start += 1;
    }
    format!("…{}", &text[start..])
}

pub(crate) fn relative(project: &Path, file: &Path) -> String {
    file.strip_prefix(project)
        .unwrap_or(file)
        .to_string_lossy()
        .replace('\\', "/")
}

/// Builds the project into `output`.
pub fn check_build(project: &Path, output: &Path) -> StepReport {
    let started = Instant::now();
    match build(project, output) {
        Ok(()) => {
            let size = fs::metadata(output).map(|m| m.len()).unwrap_or_default();
            report(
                StepKind::Build,
                started,
                Outcome::Passed,
                said(
                    "build_ok",
                    [("kb", size.div_ceil(1024).to_string())],
                    format!("place built ({} KB)", size.div_ceil(1024)),
                ),
            )
        }
        Err(error) => {
            let mut step = report(
                StepKind::Build,
                started,
                Outcome::Failed,
                said("build_failed", [], "the build failed".to_owned()),
            );
            step.diagnostics.push(Diagnostic {
                severity: Severity::Error,
                file: None,
                line: None,
                message: error.to_string(),
            });
            step
        }
    }
}

/// The telemetry kit PilotBlox installs (server `kit.ts`, TELEMETRY_FOLDER):
/// our code in our style, so the creator's formatting rules do not judge it.
const KIT_FOLDER: &str = "src/server/PilotBlox";

/// Whether `file` is part of the kit PilotBlox installs in the game.
fn in_kit(project: &Path, file: &Path) -> bool {
    file.strip_prefix(project)
        .is_ok_and(|rest| rest.starts_with(KIT_FOLDER))
}

/// Folders never scanned for source files.
const SKIPPED_DIRS: [&str; 5] = [".git", "build", "node_modules", "Packages", "DevPackages"];

/// Luau and Lua files under `project`, sorted, skipping build output,
/// dependencies and hidden folders.
pub fn luau_files(project: &Path) -> Vec<PathBuf> {
    let mut found = Vec::new();
    let mut pending = vec![project.to_path_buf()];
    while let Some(dir) = pending.pop() {
        let Ok(entries) = fs::read_dir(&dir) else {
            continue;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            let name = entry.file_name().to_string_lossy().into_owned();
            let Ok(kind) = entry.file_type() else {
                continue;
            };
            if kind.is_dir() {
                if !name.starts_with('.') && !SKIPPED_DIRS.contains(&name.as_str()) {
                    pending.push(path);
                }
            } else if kind.is_file() && (name.ends_with(".luau") || name.ends_with(".lua")) {
                found.push(path);
            }
        }
    }
    found.sort();
    found
}

/// The project's `stylua.toml` (or `.stylua.toml`), or StyLua's defaults.
fn stylua_config(project: &Path) -> Result<stylua_lib::Config, String> {
    for name in ["stylua.toml", ".stylua.toml"] {
        let path = project.join(name);
        if let Ok(text) = fs::read_to_string(&path) {
            return toml::from_str(&text).map_err(|e| format!("{name}: {e}"));
        }
    }
    Ok(stylua_lib::Config::default())
}

/// Checks formatting with StyLua; with `write`, also rewrites the files
/// that differ. Files StyLua cannot parse are reported as such.
pub fn check_format(project: &Path, write: bool) -> StepReport {
    let started = Instant::now();
    let config = match stylua_config(project) {
        Ok(config) => config,
        Err(message) => {
            let mut step = report(
                StepKind::Format,
                started,
                Outcome::Failed,
                said(
                    "format_settings_invalid",
                    [],
                    "the StyLua settings are invalid".to_owned(),
                ),
            );
            step.diagnostics.push(Diagnostic {
                severity: Severity::Error,
                file: None,
                line: None,
                message,
            });
            return step;
        }
    };
    let files: Vec<PathBuf> = luau_files(project)
        .into_iter()
        .filter(|file| !in_kit(project, file))
        .collect();
    if files.is_empty() {
        return report(
            StepKind::Format,
            started,
            Outcome::Skipped,
            said("no_luau_files", [], "no Luau files".to_owned()),
        );
    }

    let mut diagnostics = Vec::new();
    let mut rewritten = 0;
    for file in &files {
        let shown = relative(project, file);
        let Ok(code) = fs::read_to_string(file) else {
            diagnostics.push(Diagnostic {
                severity: Severity::Error,
                file: Some(shown),
                line: None,
                message: "could not read the file as text".to_owned(),
            });
            continue;
        };
        match stylua_lib::format_code(&code, config, None, stylua_lib::OutputVerification::None) {
            Ok(formatted) if formatted == code => {}
            Ok(formatted) => {
                if write && fs::write(file, &formatted).is_ok() {
                    rewritten += 1;
                } else {
                    diagnostics.push(Diagnostic {
                        severity: Severity::Error,
                        file: Some(shown),
                        line: None,
                        message: "not formatted".to_owned(),
                    });
                }
            }
            Err(error) => diagnostics.push(Diagnostic {
                severity: Severity::Error,
                file: Some(shown),
                line: None,
                message: format!("could not be parsed: {error}"),
            }),
        }
    }

    let total = files.len();
    let (outcome, summary) = match (diagnostics.len(), rewritten) {
        (0, 0) => (
            Outcome::Passed,
            said(
                "format_ok",
                [("total", total.to_string())],
                format!("{total} files formatted"),
            ),
        ),
        (0, n) => (
            Outcome::Passed,
            said(
                "format_rewritten",
                [("n", n.to_string()), ("total", total.to_string())],
                format!("{n} of {total} files reformatted"),
            ),
        ),
        (bad, _) => (
            Outcome::Failed,
            said(
                "format_attention",
                [("bad", bad.to_string()), ("total", total.to_string())],
                format!("{bad} of {total} files need attention"),
            ),
        ),
    };
    let mut step = report(StepKind::Format, started, outcome, summary);
    step.diagnostics = diagnostics;
    step
}

/// `"N passed, M failed"` from test output, if present (last occurrence).
pub fn test_counts(output: &str) -> Option<(u32, u32)> {
    output.lines().rev().find_map(|line| {
        let words: Vec<&str> = line
            .split(|c: char| c == ',' || c.is_whitespace())
            .filter(|w| !w.is_empty())
            .collect();
        let at = |word: &str| words.iter().position(|w| *w == word);
        let (p, f) = (at("passed")?, at("failed")?);
        let passed = words.get(p.checked_sub(1)?)?.parse().ok()?;
        let failed = words.get(f.checked_sub(1)?)?.parse().ok()?;
        Some((passed, failed))
    })
}

/// Runs the project's `tests/run.luau` with Lune in a child process of the
/// toolchain binary `exe`.
pub fn check_tests(exe: &Path, project: &Path, timeout: Duration) -> StepReport {
    let started = Instant::now();
    let script = project.join(TEST_SCRIPT);
    if !script.is_file() {
        return report(
            StepKind::Test,
            started,
            Outcome::Skipped,
            said(
                "tests_missing",
                [("script", TEST_SCRIPT.to_owned())],
                format!("no {TEST_SCRIPT}"),
            ),
        );
    }
    match run_luau_isolated(exe, &script, project, timeout) {
        Ok(output) => {
            let text = format!(
                "{}{}",
                String::from_utf8_lossy(&output.stdout),
                String::from_utf8_lossy(&output.stderr)
            );
            let counts = test_counts(&text);
            let passed = output.status.success() && counts.is_none_or(|(_, failed)| failed == 0);
            let summary = match counts {
                Some((p, f)) => said(
                    "tests_counts",
                    [("passed", p.to_string()), ("failed", f.to_string())],
                    format!("{p} passed, {f} failed"),
                ),
                None if passed => said("tests_passed", [], "tests passed".to_owned()),
                None => {
                    let code = output.status.code().unwrap_or(-1);
                    said(
                        "tests_failed_exit",
                        [("code", code.to_string())],
                        format!("tests failed (exit code {code})"),
                    )
                }
            };
            let mut step = report(
                StepKind::Test,
                started,
                if passed {
                    Outcome::Passed
                } else {
                    Outcome::Failed
                },
                summary,
            );
            step.output = tail(&text, MAX_OUTPUT_BYTES);
            step
        }
        Err(error) => {
            let summary = match error {
                ToolchainError::TimedOut(limit) => said(
                    "tests_timeout",
                    [("seconds", limit.as_secs().to_string())],
                    format!("tests did not finish within {} s", limit.as_secs()),
                ),
                _ => said("tests_no_start", [], "tests could not start".to_owned()),
            };
            let mut step = report(StepKind::Test, started, Outcome::Failed, summary);
            step.diagnostics.push(Diagnostic {
                severity: Severity::Error,
                file: None,
                line: None,
                message: error.to_string(),
            });
            step
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn counts_from_test_output() {
        assert_eq!(test_counts("ok\n125 passed, 0 failed\n"), Some((125, 0)));
        assert_eq!(
            test_counts("Tests: 3 passed, 2 failed (in 1s)"),
            Some((3, 2))
        );
        assert_eq!(
            test_counts("1 passed, 1 failed\n...\n4 passed, 0 failed"),
            Some((4, 0))
        );
        assert_eq!(test_counts("all good"), None);
        assert_eq!(test_counts("passed, failed"), None);
    }

    #[test]
    fn the_telemetry_kit_is_not_judged_by_the_creators_formatting() {
        let dir = std::env::temp_dir().join(format!("pilotblox-kit-format-{}", std::process::id()));
        let kit = dir.join("src/server/PilotBlox");
        fs::create_dir_all(&kit).unwrap();
        fs::write(kit.join("Core.luau"), "local x    =   1\nreturn x\n").unwrap();
        fs::write(dir.join("src/server/Game.luau"), "local y = 2\nreturn y\n").unwrap();
        let step = check_format(&dir, false);
        assert_eq!(step.outcome, Outcome::Passed, "{:?}", step.diagnostics);
        assert!(in_kit(&dir, &kit.join("Core.luau")));
        assert!(!in_kit(&dir, &dir.join("src/server/Game.luau")));
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn tail_keeps_the_end_on_a_char_boundary() {
        assert_eq!(tail("abc", 5), "abc");
        assert_eq!(tail("aéé", 2), "…é");
    }
}
