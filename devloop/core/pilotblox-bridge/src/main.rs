//! `pilotblox-bridge <ws-url> <project-folder> [--token <access-token>]`: the
//! app's connection to the server as a standalone program, for tests. The
//! token can also come from `DEVLOOP_BRIDGE_TOKEN`, which keeps it off the
//! command line.

use pilotblox_core::project::ProjectRoot;
use std::path::PathBuf;
use std::process::ExitCode;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let (positional, token) = match args.as_slice() {
        [url, folder] => (
            [url, folder],
            std::env::var("DEVLOOP_BRIDGE_TOKEN")
                .ok()
                .filter(|t| !t.is_empty()),
        ),
        [url, folder, flag, token] if flag == "--token" => ([url, folder], Some(token.clone())),
        _ => {
            eprintln!("usage: pilotblox-bridge <ws-url> <project-folder> [--token <access-token>]");
            return ExitCode::from(2);
        }
    };
    let [url, folder] = positional;
    let root = match ProjectRoot::new(&PathBuf::from(folder)) {
        Ok(root) => root,
        Err(err) => {
            eprintln!("{err}");
            return ExitCode::from(1);
        }
    };
    match pilotblox_bridge::serve(url, token.as_deref(), &root) {
        Ok(answered) => {
            eprintln!("server closed; {answered} tool calls answered");
            ExitCode::SUCCESS
        }
        Err(pilotblox_bridge::BridgeError::Unauthorized) => {
            eprintln!("unauthorized");
            ExitCode::from(3)
        }
        Err(err) => {
            eprintln!("{err}");
            ExitCode::from(1)
        }
    }
}
