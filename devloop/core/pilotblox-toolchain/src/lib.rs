//! The Roblox toolchain, embedded: Rojo builds places in-process; Lune runs
//! Luau scripts (a project's tests). The app never needs rojo or lune
//! installed on the creator's machine.
//!
//! Lune scripts are the creator's own code and may block, loop or change the
//! working directory, so the app runs them through the `pilotblox-toolchain`
//! binary in a child process ([`run_luau_isolated`]), never in the app itself.

pub mod checks;
pub mod lint;

use std::io::Read;
use std::path::{Path, PathBuf};
use std::process::{Command, Output, Stdio};
use std::time::{Duration, Instant};
use thiserror::Error;

#[derive(Debug, Error)]
pub enum ToolchainError {
    #[error("project not found: {0}")]
    ProjectNotFound(PathBuf),
    #[error("script not found: {0}")]
    ScriptNotFound(PathBuf),
    #[error("rojo build failed: {0}")]
    Rojo(String),
    #[error("lune failed to run the script: {0}")]
    Lune(String),
    #[error("could not start the toolchain process: {0}")]
    Spawn(#[from] std::io::Error),
    #[error("script stopped after {0:?} without finishing")]
    TimedOut(Duration),
    #[error("the Rojo project points outside its folder: {0}")]
    OutsideProject(String),
}

/// Where Rojo looks for a project: a folder holding `default.project.json`,
/// or a `*.project.json` file.
pub fn project_file(project: &Path) -> Option<PathBuf> {
    if project.is_file() {
        let name = project.file_name()?.to_string_lossy();
        return name
            .ends_with(".project.json")
            .then(|| project.to_path_buf());
    }
    let default = project.join("default.project.json");
    default.is_file().then_some(default)
}

/// Builds a Rojo project into a place or model file (`.rbxl`, `.rbxlx`, `.rbxm`, `.rbxmx`).
pub fn build(project: &Path, output: &Path) -> Result<(), ToolchainError> {
    let Some(file) = project_file(project) else {
        return Err(ToolchainError::ProjectNotFound(project.to_path_buf()));
    };
    let root = file
        .parent()
        .unwrap_or(project)
        .canonicalize()
        .map_err(ToolchainError::Spawn)?;
    paths_inside(&file, &root, 0)?;
    librojo::cli::BuildCommand {
        project: project.to_path_buf(),
        output: Some(output.to_path_buf()),
        plugin: None,
        watch: false,
    }
    .run()
    .map_err(|err| ToolchainError::Rojo(format!("{err:#}")))
}

/// The agent can write `*.project.json`, and a `$path` that leaves the project
/// would pull outside files into the place that gets published (F5.11). Every
/// `$path` (nested project files included) must resolve inside `root`.
fn paths_inside(file: &Path, root: &Path, depth: usize) -> Result<(), ToolchainError> {
    if depth > 8 {
        return Err(ToolchainError::OutsideProject(
            "project files nest too deep".into(),
        ));
    }
    let text = std::fs::read_to_string(file).map_err(ToolchainError::Spawn)?;
    let json: serde_json::Value = serde_json::from_str(text.trim_start_matches('\u{feff}'))
        .map_err(|err| ToolchainError::Rojo(format!("{}: {err}", file.display())))?;
    let dir = file.parent().unwrap_or(root);
    let mut paths = Vec::new();
    collect_paths(&json, &mut paths);
    for value in paths {
        let written = Path::new(&value);
        let lexical_escape = written.is_absolute()
            || written.components().any(|c| {
                matches!(
                    c,
                    std::path::Component::ParentDir | std::path::Component::Prefix(_)
                )
            });
        let real = dir.join(written).canonicalize().ok();
        let outside = match &real {
            Some(real) => !real.starts_with(root),
            None => lexical_escape,
        };
        if outside {
            return Err(ToolchainError::OutsideProject(value));
        }
        if let Some(real) = real
            && real.is_file()
            && real.to_string_lossy().ends_with(".project.json")
        {
            paths_inside(&real, root, depth + 1)?;
        }
    }
    Ok(())
}

fn collect_paths(value: &serde_json::Value, out: &mut Vec<String>) {
    match value {
        serde_json::Value::Object(map) => {
            for (key, child) in map {
                match (key.as_str(), child) {
                    ("$path", serde_json::Value::String(path)) => out.push(path.clone()),
                    // `{ "optional": "..." }`
                    ("$path", serde_json::Value::Object(paths)) => {
                        out.extend(paths.values().filter_map(|p| p.as_str().map(str::to_owned)));
                    }
                    _ => collect_paths(child, out),
                }
            }
        }
        serde_json::Value::Array(items) => items.iter().for_each(|item| collect_paths(item, out)),
        _ => {}
    }
}

/// Runs a Luau script with Lune in this process and returns its exit status
/// (0 = success). Only for the toolchain binary: see [`run_luau_isolated`].
pub fn run_luau(script: &Path) -> Result<u8, ToolchainError> {
    if !script.is_file() {
        return Err(ToolchainError::ScriptNotFound(script.to_path_buf()));
    }
    async_io::block_on(async {
        // No environment for scripts: it can hold the user's secrets.
        let mut runtime = lune::Runtime::new()
            .map_err(|err| ToolchainError::Lune(err.to_string()))?
            .with_env(Vec::<(String, String)>::new());
        let values = runtime
            .run_file(script.to_path_buf())
            .await
            .map_err(|err| ToolchainError::Lune(err.to_string()))?;
        Ok(values.status())
    })
}

/// Arguments for the toolchain binary to run `script` with `cwd` as its
/// working directory. Pure, so the protocol between app and binary is tested.
pub fn run_args(script: &Path, cwd: &Path) -> Vec<String> {
    vec![
        "run".into(),
        script.to_string_lossy().into_owned(),
        "--cwd".into(),
        cwd.to_string_lossy().into_owned(),
    ]
}

/// Console programs run without a window: from the app (a GUI process) each
/// one would otherwise flash a console on Windows.
pub fn no_window(command: &mut Command) -> &mut Command {
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        const CREATE_NO_WINDOW: u32 = 0x0800_0000;
        command.creation_flags(CREATE_NO_WINDOW);
    }
    command
}

/// Runs a Luau script in a child process of the toolchain binary `exe`,
/// capturing its output. The process is killed after `timeout`.
pub fn run_luau_isolated(
    exe: &Path,
    script: &Path,
    cwd: &Path,
    timeout: Duration,
) -> Result<Output, ToolchainError> {
    if !script.is_file() {
        return Err(ToolchainError::ScriptNotFound(script.to_path_buf()));
    }
    let mut child = no_window(&mut Command::new(exe))
        .args(run_args(script, cwd))
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()?;
    // Drain both pipes on their own threads so a chatty script cannot block
    // on a full pipe while we wait for it.
    let stdout = drain(child.stdout.take());
    let stderr = drain(child.stderr.take());
    let started = Instant::now();
    let status = loop {
        if let Some(status) = child.try_wait()? {
            break status;
        }
        if started.elapsed() >= timeout {
            let _ = child.kill();
            let _ = child.wait();
            return Err(ToolchainError::TimedOut(timeout));
        }
        std::thread::sleep(Duration::from_millis(20));
    };
    Ok(Output {
        status,
        stdout: stdout.join().unwrap_or_default(),
        stderr: stderr.join().unwrap_or_default(),
    })
}

fn drain<R: Read + Send + 'static>(pipe: Option<R>) -> std::thread::JoinHandle<Vec<u8>> {
    std::thread::spawn(move || {
        let mut buffer = Vec::new();
        if let Some(mut pipe) = pipe {
            let _ = pipe.read_to_end(&mut buffer);
        }
        buffer
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_project_files() {
        let dir = tempfile::tempdir().unwrap();
        assert_eq!(project_file(dir.path()), None);
        std::fs::write(dir.path().join("default.project.json"), "{}").unwrap();
        assert_eq!(
            project_file(dir.path()),
            Some(dir.path().join("default.project.json"))
        );
        let named = dir.path().join("game.project.json");
        std::fs::write(&named, "{}").unwrap();
        assert_eq!(project_file(&named), Some(named.clone()));
        assert_eq!(project_file(&dir.path().join("readme.md")), None);
    }

    #[test]
    fn run_args_carry_script_and_cwd() {
        let args = run_args(Path::new("tests/run.luau"), Path::new("/repo"));
        assert_eq!(args, ["run", "tests/run.luau", "--cwd", "/repo"]);
    }
}
