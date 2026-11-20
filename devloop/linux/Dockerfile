# Linux build of the PilotBlox app (F0.5): Debian 12 with Rust, Node 22 and
# Tauri 2's system libraries. Build context is devloop/ (see .dockerignore).
#
#   docker build -f linux/Dockerfile -t pilotblox-linux .
#   docker run --rm -v "<out-dir>:/out" pilotblox-linux
#
# The image only builds; the AppImage is copied to /out.
FROM node:22-bookworm AS node

FROM rust:1-bookworm
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
 && ln -s /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

# Tauri 2 prerequisites on Debian (tauri.app, "Prerequisites", Linux).
RUN apt-get update && apt-get install -y --no-install-recommends \
      libwebkit2gtk-4.1-dev build-essential curl wget file libxdo-dev \
      libssl-dev libayatana-appindicator3-dev librsvg2-dev xdg-utils \
 && rm -rf /var/lib/apt/lists/*

# linuxdeploy (used to make the AppImage) is itself an AppImage; containers
# have no FUSE, so it must extract itself instead of mounting.
ENV APPIMAGE_EXTRACT_AND_RUN=1

WORKDIR /src
COPY . .
RUN cd app && npm ci

CMD set -e; \
    cargo test -p pilotblox-core; \
    ./tools/release.sh; \
    cp /src/target/release/bundle/appimage/*.AppImage /src/target/release/bundle/appimage/*.sig /src/target/release/bundle/deb/*.deb /out/
