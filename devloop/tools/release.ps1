# Windows release of the PilotBlox app (F5.1): one command, from devloop/.
#
#   ./tools/release.ps1 [-Bump patch|minor|major|x.y.z] [-NoBump] [-NoPublish] [-Mandatory]
#
# 0. the next version (tools/version.mjs: patch by default) written in every
# file that holds it; the working tree must be clean so the release commit
# holds only that. After a good build: one commit "Release x.y.z", the tag
# vx.y.z, and release-notes.txt next to the installers (the commits since the
# last release). A failed build puts the old version back. -NoBump rebuilds
# the current version without a commit or tag.
#
# 1. third-party notices (tools/notices.mjs), 2. the toolchain sidecar in
# release mode, copied where Tauri expects it, 3. the app and its installers
# (NSIS per user and MSI) with the release config (sidecar and notices),
# 4. the SHA-256 of each installer. Uses Cargo.lock and package-lock.json as
# they are (--locked, npm ci), so the same commit builds the same inputs.
# Signing the installer comes with F5.2 (certificate).
# Native tools write progress to stderr; Windows PowerShell 5.1 would turn that
# into errors under "Stop", so each step checks its exit code instead.
param(
  [string]$Bump = "patch",
  [switch]$NoBump,
  # Do not offer it as an update yet (publish later with tools/publish-release.ps1).
  [switch]$NoPublish,
  # Apps below this version must update before they go on.
  [switch]$Mandatory
)
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# A running dev server (npx tauri dev or vite, port 1420) holds files in app/node_modules and npm ci cannot replace them.
if (Get-NetTCPConnection -LocalPort 1420 -State Listen -ErrorAction SilentlyContinue) { throw "close the app's dev server (npx tauri dev / npm run dev, port 1420) before a release" }

$version = node tools/version.mjs
if ($LASTEXITCODE -ne 0) { throw "the version files disagree: $version" }
$versionFiles = @("Cargo.toml", "Cargo.lock", "app/src-tauri/tauri.conf.json", "app/package.json", "app/package-lock.json", "server/package.json", "server/package-lock.json", "site/package.json", "site/package-lock.json")
if (-not $NoBump) {
  if (git status --porcelain -- .) { throw "commit or stash your changes first: the release commit must hold only the new version" }
  $notes = node tools/version.mjs notes
  $version = node tools/version.mjs bump $Bump
  if ($LASTEXITCODE -ne 0) { throw "version bump failed: $version" }
}
Write-Host "PilotBlox $version"

function Undo-Bump {
  # From the repository root whatever folder the build was in.
  if (-not $NoBump) { git -C $root checkout -- @versionFiles app/src-tauri/resources/THIRD-PARTY-NOTICES.txt; Write-Warning "build failed: the version is back to what it was" }
}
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
if (-not $env:TAURI_SIGNING_PRIVATE_KEY) { Undo-Bump; throw "the updater key is missing: put it in $key or in TAURI_SIGNING_PRIVATE_KEY" }

node tools/notices.mjs $triple
if ($LASTEXITCODE -ne 0) { Undo-Bump; throw "notices failed" }

cargo build --release --locked -p pilotblox-toolchain
if ($LASTEXITCODE -ne 0) { Undo-Bump; throw "toolchain build failed" }
New-Item -ItemType Directory -Force app/src-tauri/binaries | Out-Null
Copy-Item target/release/pilotblox-toolchain.exe "app/src-tauri/binaries/pilotblox-toolchain-$triple.exe" -Force -ErrorAction Stop

try { & "$PSScriptRoot/prepare-clips.ps1" } catch { Undo-Bump; throw }

Push-Location app
try {
  npm ci --no-audit --no-fund
  if ($LASTEXITCODE -ne 0) { Undo-Bump; throw "npm ci failed" }
  npx tauri build --config src-tauri/tauri.release.conf.json --config src-tauri/tauri.clips.conf.json --bundles nsis msi -- --locked
  if ($LASTEXITCODE -ne 0) { Undo-Bump; throw "tauri build failed" }
} finally {
  Pop-Location
}

Get-ChildItem "target/release/bundle/nsis/PilotBlox_${version}_*", "target/release/bundle/msi/PilotBlox_${version}_*" | ForEach-Object {
  "{0}  {1}  {2:N1} MB" -f (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower(), $_.FullName, ($_.Length / 1MB)
}

# Only this version's installers: older ones stay in the folder from earlier builds.
$bundle = "target/release/bundle"
if (-not $NoBump) {
  Set-Content -Path "$bundle/nsis/release-notes.txt" -Value $notes -Encoding utf8
  git add -- @versionFiles app/src-tauri/resources/THIRD-PARTY-NOTICES.txt
  git commit -q -m "Release $version"
  git tag "v$version"
  Write-Host "committed and tagged v$version (not pushed: git push --follow-tags)"
}
Write-Host ""
Write-Host "Install on this computer: $bundle/nsis/PilotBlox_${version}_x64-setup.exe"
# Offered as an update: uploaded to the server and added to the feed (apps see it within the hour).
if ($NoPublish) {
  Write-Host "Not offered as an update yet: ./tools/publish-release.ps1 -Version $version$(if ($Mandatory) { ' -Mandatory' })"
} else {
  & "$PSScriptRoot/publish-release.ps1" -Version $version -Mandatory:$Mandatory
  if (-not $?) { Write-Warning "the release is built and committed but not on the update feed: run ./tools/publish-release.ps1 -Version $version" }
}
