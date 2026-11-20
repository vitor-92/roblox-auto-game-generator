//! `pilotblox-toolchain`: the child process the app uses for Rojo and Lune.
//!
//!   pilotblox-toolchain build <project> <output>
//!   pilotblox-toolchain run <script.luau> [--cwd <dir>]
//!
//! Exit code: the script's status for `run`, 0 for a good build, 2 for usage
//! errors, 1 for any other failure (message on stderr).

use std::path::PathBuf;
use std::process::ExitCode;

const USAGE: &str =
    "usage: pilotblox-toolchain build <project> <output> | run <script> [--cwd <dir>]";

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
        _ => {
            eprintln!("{USAGE}");
            ExitCode::from(2)
        }
    }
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
