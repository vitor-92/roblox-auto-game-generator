# Build one game with Rojo and publish it to its universe through Open Cloud.
# The argument is the game's folder name under games/ (its id in portfolio/slots.json).
# Usage: ./scripts/publish.ps1 01-star-garden [-VersionType saved|published]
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

# Imported games carry their own selene.toml and are linted from their folder
# (style warnings allowed); games on the shared base use the repository config.
if (Test-Path "$root/games/$Slot/selene.toml") {
    Push-Location "$root/games/$Slot"
    try { selene --allow-warnings src } finally { Pop-Location }
} else {
    selene "$root/games/$Slot" "$root/shared"
}
if ($LASTEXITCODE -ne 0) { throw 'selene failed.' }

rojo build "$root/games/$Slot" -o $place
if ($LASTEXITCODE -ne 0) { throw 'rojo build failed.' }

# The key goes through the environment so it never shows on a command line.
$env:RBXCLOUD_API_KEY = $env:ROBLOX_API_KEY

# Roblox answers 409 "Server is busy", 429 and 5xx on transient overload;
# those are retried with growing waits. Anything else fails at once.
$waits = @(15, 45, 90)
for ($attempt = 0; ; $attempt++) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $output = (& rbxcloud experience publish --filename $place --place-id $entry.placeId --universe-id $entry.universeId --version-type $VersionType 2>&1 |
        ForEach-Object { "$_" }) -join "`n"
    $code = $LASTEXITCODE
    $ErrorActionPreference = $previous

    if ($code -eq 0) {
        $output
        break
    }
    $transient = $output -match 'http (409|429|5\d\d)' -or $output -match 'Server is busy'
    if (-not $transient -or $attempt -ge $waits.Count) {
        Write-Host $output
        throw 'publish failed.'
    }
    Write-Host "publish attempt $($attempt + 1) failed with a transient error; retrying in $($waits[$attempt])s"
    Write-Host $output
    Start-Sleep -Seconds $waits[$attempt]
}
