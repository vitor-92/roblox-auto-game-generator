# Copies one portfolio game into a folder of its own so the PilotBlox app can
# open it as a project (the app refuses folders inside another repository).
# The game's own files and the shared base it uses (shared/src,
# shared/client) are copied; "../../shared/..." paths in the Rojo project
# become "shared/...", and pilotblox.json gets the ids from portfolio/slots.json.
#
#   ./devloop/tools/standalone-game.ps1 06-bait-buddy C:\Users\me\games\bait-buddy
#
# The destination must not exist yet. Nothing in this repository changes.
param(
    [Parameter(Mandatory = $true)][string]$Slot,
    [Parameter(Mandatory = $true)][string]$Destination
)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path "$PSScriptRoot/../.."
$game = Join-Path $root "games/$Slot"
if (-not (Test-Path "$game/default.project.json")) { throw "No Rojo project at games/$Slot." }
if (Test-Path $Destination) { throw "$Destination already exists." }

New-Item -ItemType Directory -Force $Destination | Out-Null
# Game files, without build output or local tool state.
Get-ChildItem $game -Force | Where-Object { $_.Name -notin @('build', '.git', 'node_modules') } |
    ForEach-Object { Copy-Item $_.FullName -Destination $Destination -Recurse }

$project = Get-Content "$game/default.project.json" -Raw
foreach ($part in @('src', 'client')) {
    if ($project -match [regex]::Escape("../../shared/$part")) {
        New-Item -ItemType Directory -Force "$Destination/shared" | Out-Null
        Copy-Item (Join-Path $root "shared/$part") -Destination "$Destination/shared/$part" -Recurse
    }
}
$project = $project.Replace('../../shared/', 'shared/')
if ($project -match '\.\./') { throw 'The project still points outside its folder; copy those paths by hand.' }
[IO.File]::WriteAllText("$Destination/default.project.json", $project)

# Repository-level lint and format settings, if the game has none of its own.
foreach ($file in @('selene.toml', 'stylua.toml')) {
    if (-not (Test-Path "$Destination/$file") -and (Test-Path (Join-Path $root $file))) {
        Copy-Item (Join-Path $root $file) "$Destination/$file"
    }
}
if (Test-Path "$Destination/selene.toml") {
    # The repository's excludes name other games; they mean nothing here.
    $selene = (Get-Content "$Destination/selene.toml") | Where-Object { $_ -notmatch '^\s*exclude\s*=' }
    [IO.File]::WriteAllLines("$Destination/selene.toml", $selene)
}

$entry = (Get-Content (Join-Path $root 'portfolio/slots.json') -Raw | ConvertFrom-Json).slots | Where-Object { $_.slot -eq $Slot }
if ($entry -and $entry.universeId -and $entry.placeId) {
    $settings = [ordered]@{ universeId = [int64]$entry.universeId; placeId = [int64]$entry.placeId }
    [IO.File]::WriteAllText("$Destination/pilotblox.json", ($settings | ConvertTo-Json) + "`n")
}
Write-Host "copied games/$Slot to $Destination"
