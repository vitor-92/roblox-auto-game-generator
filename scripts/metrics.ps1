# Read the daily metrics a slot's game wrote with the shared Metrics module.
# Usage: ./scripts/metrics.ps1 02-daily-tower [-Days 7]
# Prints JSON: one entry per UTC day (newest first) with raw sums, maxima,
# top errors and derived rates. Days without data have "players": 0.
# Requires: ROBLOX_API_KEY (environment or .env) with DataStore read/list
# access, and "gameKey" set for the slot in portfolio/slots.json.
param(
    [Parameter(Mandatory = $true)][string]$Slot,
    [int]$Days = 7
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

if (-not $env:ROBLOX_API_KEY -and (Test-Path "$root/.env")) {
    $line = Get-Content "$root/.env" | Where-Object { $_ -match '^\s*ROBLOX_API_KEY\s*=' } | Select-Object -First 1
    if ($line) { $env:ROBLOX_API_KEY = ($line -replace '^\s*ROBLOX_API_KEY\s*=\s*', '').Trim().Trim('"', "'") }
}
if (-not $env:ROBLOX_API_KEY) { throw 'ROBLOX_API_KEY is not set (environment or .env).' }
$env:RBXCLOUD_API_KEY = $env:ROBLOX_API_KEY

$entry = (Get-Content "$root/portfolio/slots.json" -Raw | ConvertFrom-Json).slots |
    Where-Object { $_.slot -eq $Slot }
if (-not $entry) { throw "Slot '$Slot' not found in portfolio/slots.json." }
if (-not $entry.gameKey) { throw "Slot '$Slot' has no gameKey." }
$store = "$($entry.gameKey)_metrics_v1"
$universe = [string]$entry.universeId

function Invoke-Cloud([string[]]$CloudArgs) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $text = (& rbxcloud @CloudArgs 2>&1 | ForEach-Object { "$_" }) -join "`n"
    $code = $LASTEXITCODE
    $ErrorActionPreference = $previous
    if ($code -eq 0) { return $text }
    if ($text -match 'NOT_FOUND') { return $null }
    throw "rbxcloud failed: $text"
}

function Add-Map($target, $source, [switch]$Max) {
    if (-not $source) { return }
    foreach ($property in $source.PSObject.Properties) {
        $value = [double]$property.Value
        if (-not $target.ContainsKey($property.Name)) { $target[$property.Name] = $value }
        elseif ($Max) { $target[$property.Name] = [Math]::Max($target[$property.Name], $value) }
        else { $target[$property.Name] += $value }
    }
}

function Read-Day([string]$day) {
    $sums = @{}; $maxes = @{}; $errors = @{}
    $cursor = $null
    do {
        $listArgs = @('datastore', 'list', '--datastore-name', $store, '--prefix', "$day/", '--limit', '100', '--universe-id', $universe)
        if ($cursor) { $listArgs += @('--cursor', $cursor) }
        $text = Invoke-Cloud $listArgs
        if (-not $text) { break }
        $page = $text | ConvertFrom-Json
        foreach ($item in $page.keys) {
            $value = Invoke-Cloud @('datastore', 'get', '--datastore-name', $store, '--key', $item.key, '--universe-id', $universe)
            if (-not $value) { continue }
            $record = $value | ConvertFrom-Json
            Add-Map $sums $record.sums
            Add-Map $maxes $record.maxes -Max
            Add-Map $errors $record.errors
        }
        $cursor = $page.nextPageCursor
    } while ($cursor)
    return @{ sums = $sums; maxes = $maxes; errors = $errors }
}

function Get-Sum($data, [string]$name) {
    if ($data.sums.ContainsKey($name)) { return $data.sums[$name] } else { return 0 }
}

function Get-Ratio([double]$numerator, [double]$denominator) {
    if ($denominator -le 0) { return $null }
    return [Math]::Round($numerator / $denominator, 4)
}

$today = [DateTime]::UtcNow.Date
$byDay = @{}
# Read 7 extra days so D1 and D7 have their cohort day available.
for ($offset = 0; $offset -lt $Days + 7; $offset++) {
    $day = $today.AddDays(-$offset).ToString('yyyy-MM-dd')
    $byDay[$day] = Read-Day $day
}

$report = @()
for ($offset = 0; $offset -lt $Days; $offset++) {
    $date = $today.AddDays(-$offset)
    $day = $date.ToString('yyyy-MM-dd')
    $data = $byDay[$day]
    $sessions = Get-Sum $data 'sessions'
    $dau = Get-Sum $data 'dau'
    $minutes = $null
    if ($sessions -gt 0) { $minutes = [Math]::Round((Get-Sum $data 'session_seconds') / $sessions / 60, 2) }
    $topErrors = $data.errors.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 10 |
        ForEach-Object { [ordered]@{ message = $_.Key; count = $_.Value } }
    $report += [ordered]@{
        day                  = $day
        players              = $dau
        newPlayers           = Get-Sum $data 'new_players'
        sessions             = $sessions
        avgSessionMinutes    = $minutes
        peakCcu              = $(if ($data.maxes.ContainsKey('ccu')) { $data.maxes['ccu'] } else { 0 })
        d1Retention          = Get-Ratio (Get-Sum $data 'd1_return') (Get-Sum $byDay[$date.AddDays(-1).ToString('yyyy-MM-dd')] 'new_players')
        d7Retention          = Get-Ratio (Get-Sum $data 'd7_return') (Get-Sum $byDay[$date.AddDays(-7).ToString('yyyy-MM-dd')] 'new_players')
        robux                = Get-Sum $data 'robux'
        robuxPerPlayer       = Get-Ratio (Get-Sum $data 'robux') $dau
        purchasesPerPlayer   = Get-Ratio (Get-Sum $data 'purchase') $dau
        errors               = Get-Sum $data 'errors'
        topErrors            = @($topErrors)
        events               = $data.sums
    }
}

# Per-segment-type stats over the whole window, from events named
# seg_done_<type>, seg_fall_<type>, seg_quit_<type> and seg_skip_<type> (Daily Tower style).
# Hardest first: highest quit rate, then fall rate.
$segmentTotals = @{}
for ($offset = 0; $offset -lt $Days; $offset++) {
    $data = $byDay[$today.AddDays(-$offset).ToString('yyyy-MM-dd')]
    foreach ($key in $data.sums.Keys) {
        if ($key -match '^seg_(done|fall|quit|skip)_(.+)$') {
            $stat = $Matches[1]; $kind = $Matches[2]
            if (-not $segmentTotals.ContainsKey($kind)) { $segmentTotals[$kind] = @{ done = 0; fall = 0; quit = 0; skip = 0 } }
            $segmentTotals[$kind][$stat] += $data.sums[$key]
        }
    }
}
$segments = @($segmentTotals.GetEnumerator() | ForEach-Object {
    $attempts = $_.Value.done + $_.Value.quit
    [ordered]@{
        type     = $_.Key
        attempts = $attempts
        done     = $_.Value.done
        falls    = $_.Value.fall
        quits    = $_.Value.quit
        skips    = $_.Value.skip
        fallRate = Get-Ratio $_.Value.fall $attempts
        quitRate = Get-Ratio $_.Value.quit $attempts
    }
} | Sort-Object -Property @{ Expression = { $_.quitRate }; Descending = $true }, @{ Expression = { $_.fallRate }; Descending = $true })

[ordered]@{ slot = $Slot; game = $entry.game; store = $store; days = $report; segments = $segments } | ConvertTo-Json -Depth 6
exit 0
