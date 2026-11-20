# Windows release of the DevLoop app (F5.1): one command, from devloop/.
#
#   ./tools/release.ps1
#
# 1. third-party notices (tools/notices.mjs), 2. the toolchain sidecar in
# release mode, copied where Tauri expects it, 3. the app and its installers
# (NSIS per user and MSI) with the release config (sidecar and notices),
# 4. the SHA-256 of each installer. Uses Cargo.lock and package-lock.json as
# they are (--locked, npm ci), so the same commit builds the same inputs.
# Signing the installer comes with F5.2 (certificate).
# Native tools write progress to stderr; Windows PowerShell 5.1 would turn that
# into errors under "Stop", so each step checks its exit code instead.
$ErrorActionPreference = "Continue"
Set-Location (Split-Path -Parent $PSScriptRoot)
$triple = ((rustc -vV) | Select-String "^host: (.+)$").Matches[0].Groups[1].Value

node tools/notices.mjs $triple
if ($LASTEXITCODE -ne 0) { throw "notices failed" }

cargo build --release --locked -p devloop-toolchain
if ($LASTEXITCODE -ne 0) { throw "toolchain build failed" }
New-Item -ItemType Directory -Force app/src-tauri/binaries | Out-Null
Copy-Item target/release/devloop-toolchain.exe "app/src-tauri/binaries/devloop-toolchain-$triple.exe" -Force -ErrorAction Stop

Push-Location app
try {
  npm ci --no-audit --no-fund
  if ($LASTEXITCODE -ne 0) { throw "npm ci failed" }
  npx tauri build --config src-tauri/tauri.release.conf.json --bundles nsis msi -- --locked
  if ($LASTEXITCODE -ne 0) { throw "tauri build failed" }
} finally {
  Pop-Location
}

Get-ChildItem target/release/bundle/nsis/*.exe, target/release/bundle/msi/*.msi | ForEach-Object {
  "{0}  {1}  {2:N1} MB" -f (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower(), $_.FullName, ($_.Length / 1MB)
}
