#!/usr/bin/env bash
# Linux release of the DevLoop app (F5.1): one command, from devloop/.
#
#   ./tools/release.sh            # on a Linux machine with Tauri's prerequisites
#   docker build -f linux/Dockerfile -t devloop-linux . && docker run --rm -v "$PWD/out:/out" devloop-linux
#
# Same steps as tools/release.ps1: notices, toolchain sidecar, AppImage and
# .deb with the release config, then the SHA-256 of each package.
set -euo pipefail
cd "$(dirname "$0")/.."
triple="$(rustc -vV | sed -n 's/^host: //p')"

node tools/notices.mjs "$triple"
cargo build --release --locked -p devloop-toolchain
mkdir -p app/src-tauri/binaries
cp target/release/devloop-toolchain "app/src-tauri/binaries/devloop-toolchain-$triple"

(cd app && npm ci --no-audit --no-fund && npx tauri build --config src-tauri/tauri.release.conf.json --bundles appimage deb -- --locked)

sha256sum target/release/bundle/appimage/*.AppImage target/release/bundle/deb/*.deb
