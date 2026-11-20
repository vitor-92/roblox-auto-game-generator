//! `devloop-bridge <ws-url> <project-folder>`: the prototype of the app's
//! connection to the server (F0.3). The app will run the same loop.

use devloop_core::project::ProjectRoot;
use std::path::PathBuf;
use std::process::ExitCode;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [url, folder] = args.as_slice() else {
        eprintln!("usage: devloop-bridge <ws-url> <project-folder>");
        return ExitCode::from(2);
    };
    let root = match ProjectRoot::new(&PathBuf::from(folder)) {
        Ok(root) => root,
        Err(err) => {
            eprintln!("{err}");
            return ExitCode::from(1);
        }
    };
    match devloop_bridge::serve(url, &root) {
        Ok(answered) => {
            eprintln!("server closed; {answered} tool calls answered");
            ExitCode::SUCCESS
        }
        Err(err) => {
            eprintln!("{err}");
            ExitCode::from(1)
        }
    }
}
