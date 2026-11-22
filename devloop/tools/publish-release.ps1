# Offers a built release as an update (F5.4): uploads the Windows installer
# to PilotBlox's server and adds it to the update feed, so every app sees it
# on its next check. release.ps1 runs this at the end; run it alone to
# publish again or to mark a version mandatory:
#
#   ./tools/publish-release.ps1 [-Version x.y.z] [-Mandatory]
#
# -Mandatory: apps below this version must update before they go on (use it
# when the server stops accepting older apps). The installer is served from
# <api>/downloads/<file>; the app checks the package's signature with the
# updater key built into it, so the server cannot push a package we did not
# sign.
#
# Requires PILOTBLOX_RELEASE_TOKEN (environment or the repository's .env),
# the same value as DEVLOOP_RELEASE_TOKEN on the server. It is never printed.
param(
  [string]$Version = "",
  [switch]$Mandatory,
  [string]$Api = $(if ($env:PILOTBLOX_API) { $env:PILOTBLOX_API } else { "https://api.pilotblox.com" })
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$repo = Split-Path -Parent $root

if (-not $Version) { $Version = node "$root/tools/version.mjs" }
$bundle = "$root/target/release/bundle/nsis"
$file = "PilotBlox_${Version}_x64-setup.exe"
$installer = Join-Path $bundle $file
$signature = "$installer.sig"
if (-not (Test-Path $installer) -or -not (Test-Path $signature)) { throw "build $Version first (./tools/release.ps1): $file and its .sig are missing" }

# The token: environment first, else the one line in .env (nothing else of .env is read into a variable).
$token = $env:PILOTBLOX_RELEASE_TOKEN
if (-not $token -and (Test-Path "$repo/.env")) {
  $line = Get-Content "$repo/.env" | Where-Object { $_ -match '^\s*PILOTBLOX_RELEASE_TOKEN\s*=' } | Select-Object -First 1
  if ($line) { $token = ($line -replace '^\s*PILOTBLOX_RELEASE_TOKEN\s*=\s*', '').Trim().Trim('"') }
}
if (-not $token) { throw "PILOTBLOX_RELEASE_TOKEN is not set (environment or .env)" }
$auth = @{ Authorization = "Bearer $token" }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# The token first, with an empty request: a wrong token on the upload only shows as "connection closed".
try {
  Invoke-RestMethod -Method Post -Uri "$Api/releases" -Headers $auth -Body "{}" -ContentType "application/json" | Out-Null
} catch {
  $status = [int]$_.Exception.Response.StatusCode
  if ($status -eq 401) { throw "the server refused the release token: run ./tools/setup-release-token.ps1 and wait for Railway's redeploy (about 2 minutes)" }
  if ($status -eq 503) { throw "the server has no database configured" }
  if ($status -ne 400) { throw "the server did not answer as expected ($status): $($_.Exception.Message)" }
  # 400 ("upload the installer first"): the token is right.
}

Write-Host "uploading $file to $Api ..."
$uploaded = Invoke-RestMethod -Method Put -Uri "$Api/releases/files/$file" -Headers $auth -InFile $installer -ContentType "application/octet-stream" -TimeoutSec 600
$local = (Get-FileHash $installer -Algorithm SHA256).Hash.ToLower()
if ($uploaded.sha256 -ne $local) { throw "the server stored a different file (sha256 $($uploaded.sha256), local $local)" }

$notesFile = Join-Path $bundle "release-notes.txt"
$notes = if (Test-Path $notesFile) { (Get-Content $notesFile -Raw -Encoding utf8).Trim() } else { "" }
$body = @{
  version   = $Version
  target    = "windows"
  arch      = "x86_64"
  file      = $file
  signature = (Get-Content $signature -Raw).Trim()
  notes     = $notes
  mandatory = [bool]$Mandatory
} | ConvertTo-Json -Compress
$bytes = [System.Text.Encoding]::UTF8.GetBytes($body)
$release = Invoke-RestMethod -Method Post -Uri "$Api/releases" -Headers $auth -Body $bytes -ContentType "application/json; charset=utf-8"
$kind = if ($release.mandatory) { "mandatory" } else { "optional" }
Write-Host "PilotBlox $Version is on the update feed ($kind): $($release.url)"
