# Windows release of the PilotBlox app (F5.1): one command, from devloop/.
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

# The Roblox API the linter knows: regenerated for each release when the selene CLI is installed (F5.4).
if (Get-Command selene -ErrorAction SilentlyContinue) {
  $std = Join-Path ([IO.Path]::GetTempPath()) "pilotblox-roblox-std"
  New-Item -ItemType Directory -Force $std | Out-Null
  Push-Location $std
  selene generate-roblox-std
  Pop-Location
  if ($LASTEXITCODE -eq 0 -and (Test-Path "$std/roblox.yml")) { Copy-Item "$std/roblox.yml" core/pilotblox-toolchain/roblox-std.yml -Force } else { Write-Warning "roblox-std.yml not refreshed" }
}

# Update packages are signed with our updater key (kept outside the repository).
$key = Join-Path $HOME ".devloop/updater.key"
if (-not $env:TAURI_SIGNING_PRIVATE_KEY -and (Test-Path $key)) {
  $env:TAURI_SIGNING_PRIVATE_KEY = (Get-Content $key -Raw).Trim()
  $env:TAURI_SIGNING_PRIVATE_KEY_PASSWORD = ""
}
if (-not $env:TAURI_SIGNING_PRIVATE_KEY) { throw "the updater key is missing: put it in $key or in TAURI_SIGNING_PRIVATE_KEY" }

node tools/notices.mjs $triple
if ($LASTEXITCODE -ne 0) { throw "notices failed" }

cargo build --release --locked -p pilotblox-toolchain
if ($LASTEXITCODE -ne 0) { throw "toolchain build failed" }
New-Item -ItemType Directory -Force app/src-tauri/binaries | Out-Null
Copy-Item target/release/pilotblox-toolchain.exe "app/src-tauri/binaries/pilotblox-toolchain-$triple.exe" -Force -ErrorAction Stop

Push-Location app
try {
  npm ci --no-audit --no-fund
  if ($LASTEXITCODE -ne 0) { throw "npm ci failed" }
  npx tauri build --config src-tauri/tauri.release.conf.json --bundles nsis msi -- --locked
  if ($LASTEXITCODE -ne 0) { throw "tauri build failed" }
} finally {
  Pop-Location
}

Get-ChildItem target/release/bundle/nsis/*.exe, target/release/bundle/msi/*.msi, target/release/bundle/nsis/*.sig | ForEach-Object {
  "{0}  {1}  {2:N1} MB" -f (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower(), $_.FullName, ($_.Length / 1MB)
}
