#!/usr/bin/env bash
# Linux release of the PilotBlox app (F5.1): one command, from devloop/.
#
#   ./tools/release.sh            # on a Linux machine with Tauri's prerequisites
#   docker build -f linux/Dockerfile -t pilotblox-linux . && docker run --rm -v "$PWD/out:/out" pilotblox-linux
#
# Same steps as tools/release.ps1: notices, toolchain sidecar, AppImage and
# .deb with the release config, then the SHA-256 of each package.
set -euo pipefail
cd "$(dirname "$0")/.."
triple="$(rustc -vV | sed -n 's/^host: //p')"

# Update packages are signed with our updater key (kept outside the repository;
# in Docker pass it with: docker run -e TAURI_SIGNING_PRIVATE_KEY="$(cat ~/.devloop/updater.key)" ...).
if [ -z "${TAURI_SIGNING_PRIVATE_KEY:-}" ] && [ -f "$HOME/.devloop/updater.key" ]; then
  export TAURI_SIGNING_PRIVATE_KEY="$(cat "$HOME/.devloop/updater.key")"
  export TAURI_SIGNING_PRIVATE_KEY_PASSWORD=""
fi
[ -n "${TAURI_SIGNING_PRIVATE_KEY:-}" ] || { echo "the updater key is missing (TAURI_SIGNING_PRIVATE_KEY)"; exit 1; }

node tools/notices.mjs "$triple"
cargo build --release --locked -p pilotblox-toolchain
mkdir -p app/src-tauri/binaries
cp target/release/pilotblox-toolchain "app/src-tauri/binaries/pilotblox-toolchain-$triple"

(cd app && npm ci --no-audit --no-fund && npx tauri build --config src-tauri/tauri.release.conf.json --bundles appimage deb -- --locked)

sha256sum target/release/bundle/appimage/*.AppImage target/release/bundle/deb/*.deb
ls target/release/bundle/appimage/*.sig
