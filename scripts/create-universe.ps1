# Create a new private experience (universe) for a portfolio slot, the way the
# Creator Hub's "Create Experience" button does, and print its ids.
# Open Cloud has no endpoint for this, so it uses Roblox's web API with the
# account cookie (user's permission, 2026-11-19; rule in CLAUDE.md).
# Usage: ./scripts/create-universe.ps1 "Bait Buddy"
# Requires: ROBLOX_COOKIE (the .ROBLOSECURITY value) in the environment or .env.
# The cookie is never printed, logged or written anywhere else.
param(
    [Parameter(Mandatory = $true)][string]$Name
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

if (-not $env:ROBLOX_COOKIE -and (Test-Path "$root/.env")) {
    $line = Get-Content "$root/.env" | Where-Object { $_ -match '^\s*ROBLOX_COOKIE\s*=' } | Select-Object -First 1
    if ($line) { $env:ROBLOX_COOKIE = ($line -replace '^\s*ROBLOX_COOKIE\s*=\s*', '').Trim().Trim('"', "'") }
}
if (-not $env:ROBLOX_COOKIE) { throw 'ROBLOX_COOKIE is not set (environment or .env).' }

$session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
$cookie = New-Object System.Net.Cookie('.ROBLOSECURITY', $env:ROBLOX_COOKIE, '/', '.roblox.com')
$session.Cookies.Add($cookie)

# Roblox web APIs answer the first write with 403 and an x-csrf-token header;
# the same request is repeated with that token.
function Invoke-Roblox([string]$Method, [string]$Uri, $Body) {
    $json = if ($null -ne $Body) { $Body | ConvertTo-Json -Compress } else { $null }
    $headers = @{}
    for ($attempt = 0; $attempt -lt 2; $attempt++) {
        try {
            return Invoke-RestMethod -Method $Method -Uri $Uri -WebSession $session -Headers $headers `
                -ContentType 'application/json' -Body $json
        } catch {
            $response = $_.Exception.Response
            $token = if ($response) { $response.Headers['x-csrf-token'] } else { $null }
            if ($attempt -eq 0 -and $token) {
                $headers['x-csrf-token'] = $token
                continue
            }
            $status = if ($response) { [int]$response.StatusCode } else { 'no response' }
            throw "$Method $Uri failed ($status): $($_.ErrorDetails.Message)"
        }
    }
}

# 95206881 is Roblox's Baseplate template; the place is replaced on the first publish.
$created = Invoke-Roblox 'POST' 'https://apis.roblox.com/universes/v1/universes/create' @{ templatePlaceIdToUse = 95206881 }
$universeId = $created.universeId
$placeId = $created.rootPlaceId
if (-not $universeId -or -not $placeId) { throw "Unexpected answer: $($created | ConvertTo-Json -Compress)" }

# Name it; a new experience starts private and stays private.
Invoke-Roblox 'PATCH' "https://develop.roblox.com/v2/universes/$universeId/configuration" @{ name = $Name } | Out-Null

[pscustomobject]@{ universeId = $universeId; placeId = $placeId; name = $Name } | ConvertTo-Json -Compress
