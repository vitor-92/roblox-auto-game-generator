//! `pilotblox-toolchain`: the child process the app uses for Rojo and Lune.
//!
//!   pilotblox-toolchain build <project> <output>
//!   pilotblox-toolchain run <script.luau> [--cwd <dir>]
//!   pilotblox-toolchain check <project>
//!
//! `check` runs the same four steps as the app's checks (build, format, lint,
//! tests) and prints them as JSON (`{ "passed", "steps" }`); it is for our
//! own scripts outside the app (the skills' quality check).
//!
//! Exit code: the script's status for `run`, 0 for a good build, 2 for usage
//! errors, 1 for any other failure (message on stderr); `check` exits 1 when a
//! step failed.

use std::path::PathBuf;
use std::process::ExitCode;

const USAGE: &str = "usage: pilotblox-toolchain build <project> <output> | run <script> [--cwd <dir>] | check <project>";

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args
        .iter()
        .map(String::as_str)
        .collect::<Vec<_>>()
        .as_slice()
    {
        ["build", project, output] => report(
            pilotblox_toolchain::build(&PathBuf::from(project), &PathBuf::from(output)).map(|()| 0),
        ),
        ["run", script] => report(pilotblox_toolchain::run_luau(&PathBuf::from(script))),
        ["run", script, "--cwd", cwd] => {
            if let Err(err) = std::env::set_current_dir(cwd) {
                eprintln!("cannot enter {cwd}: {err}");
                return ExitCode::from(1);
            }
            report(pilotblox_toolchain::run_luau(&PathBuf::from(script)))
        }
        ["check", project] => check(&PathBuf::from(project)),
        _ => {
            eprintln!("{USAGE}");
            ExitCode::from(2)
        }
    }
}

fn check(project: &std::path::Path) -> ExitCode {
    use pilotblox_toolchain::checks::{Outcome, check_build, check_format, check_tests};
    let exe = match std::env::current_exe() {
        Ok(exe) => exe,
        Err(err) => {
            eprintln!("cannot find this program: {err}");
            return ExitCode::from(1);
        }
    };
    let place = project.join("build").join("check.rbxl");
    if let Err(err) = std::fs::create_dir_all(project.join("build")) {
        eprintln!("cannot create the build folder: {err}");
        return ExitCode::from(1);
    }
    let steps = vec![
        check_build(project, &place),
        check_format(project, false),
        pilotblox_toolchain::lint::check_lint(project),
        check_tests(&exe, project, std::time::Duration::from_secs(120)),
    ];
    let passed = steps.iter().all(|s| s.outcome != Outcome::Failed);
    println!(
        "{}",
        serde_json::json!({ "passed": passed, "steps": steps })
    );
    ExitCode::from(u8::from(!passed))
}

fn report(result: Result<u8, pilotblox_toolchain::ToolchainError>) -> ExitCode {
    match result {
        Ok(status) => ExitCode::from(status),
        Err(err) => {
            eprintln!("{err}");
            ExitCode::from(1)
        }
    }
}
