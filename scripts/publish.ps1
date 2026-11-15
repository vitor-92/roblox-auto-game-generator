# Build one slot with Rojo and publish it to its universe through Open Cloud.
# Usage: ./scripts/publish.ps1 slot-01 [-VersionType saved|published]
# Requires: $env:ROBLOX_API_KEY, rbxcloud, and universeId/placeId filled in portfolio/slots.json.
param(
    [Parameter(Mandatory = $true)][string]$Slot,
    [ValidateSet('saved', 'published')][string]$VersionType = 'saved'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

if (-not $env:ROBLOX_API_KEY -and (Test-Path "$root/.env")) {
    $line = Get-Content "$root/.env" | Where-Object { $_ -match '^\s*ROBLOX_API_KEY\s*=' } | Select-Object -First 1
    if ($line) { $env:ROBLOX_API_KEY = ($line -replace '^\s*ROBLOX_API_KEY\s*=\s*', '').Trim().Trim('"', "'") }
}
if (-not $env:ROBLOX_API_KEY) { throw 'ROBLOX_API_KEY is not set (environment or .env).' }

$entry = (Get-Content "$root/portfolio/slots.json" -Raw | ConvertFrom-Json).slots |
    Where-Object { $_.slot -eq $Slot }
if (-not $entry) { throw "Slot '$Slot' not found in portfolio/slots.json." }
if (-not $entry.universeId -or -not $entry.placeId) { throw "Slot '$Slot' has no universeId/placeId." }

New-Item -ItemType Directory -Force "$root/build" | Out-Null
$place = "$root/build/$Slot.rbxl"

selene "$root/games/$Slot" "$root/shared"
if ($LASTEXITCODE -ne 0) { throw 'selene failed.' }

rojo build "$root/games/$Slot" -o $place
if ($LASTEXITCODE -ne 0) { throw 'rojo build failed.' }

rbxcloud experience publish --filename $place --place-id $entry.placeId --universe-id $entry.universeId --version-type $VersionType --api-key $env:ROBLOX_API_KEY
if ($LASTEXITCODE -ne 0) { throw 'publish failed.' }
