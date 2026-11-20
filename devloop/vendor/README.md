# Vendored crates (modified)

`lune-std-fs` 0.4.0, `lune-std-process` 0.4.0 and `lune-std` 0.4.1 from Lune (https://github.com/lune-org/lune),
Mozilla Public License 2.0, copied from crates.io and changed by DevLoop (F5.11, 2026-11-20).
Cargo uses them through `[patch.crates-io]` in `devloop/Cargo.toml`.

Why: the agent can write the tests that the app runs with Lune. Unchanged, a test could start
programs, read any file on the computer or reach the network. The changes:

- `lune-std-fs`: every path must stay inside the project (the working directory the toolchain
  sets), `.git` included in no path, after resolving symlinks. Search for `DevLoop` in `src/lib.rs`.
- `lune-std-process`: `exec` and `create` refuse to start programs. The environment given to
  scripts is emptied by the toolchain (`Runtime::with_env`), not here.
- `lune-std` `require`: a module must resolve inside the project, never in `.git` (`src/require/loader.rs`).
- `@lune/net` is not compiled at all: Lune without its `std-net` feature, and `lune-std` 0.4.1 (also vendored) without `net` in its default features.

Under the MPL the source of these files, as changed, must be available to whoever receives the
app; they are shipped in this form and listed in THIRD-PARTY-NOTICES.txt.
