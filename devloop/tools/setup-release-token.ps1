# One-time setup of the release token (F5.4): the secret that lets
# tools/publish-release.ps1 upload installers and add releases to the update
# feed. It makes a random token, sets it on Railway as DEVLOOP_RELEASE_TOKEN
# (service "server") and appends it to the repository's .env as
# PILOTBLOX_RELEASE_TOKEN. It is never printed. Run again to replace it
# (the old line in .env is replaced too).
#
#   ./tools/setup-release-token.ps1
#
# Needs the Railway CLI signed in and linked to the devloop project (run it
# from devloop/ or devloop/server/).
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$repo = Split-Path -Parent $root
$envFile = Join-Path $repo ".env"

$bytes = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$token = -join ($bytes | ForEach-Object { $_.ToString("x2") })

Push-Location (Join-Path $root "server")
try {
  # From stdin, so the token is not in the command line; the next deploy picks it up.
  # PowerShell's pipe adds a line break after it; the server trims it.
  $token | railway variables --service server --set-from-stdin DEVLOOP_RELEASE_TOKEN *> $null
  if ($LASTEXITCODE -ne 0) { throw "railway could not set DEVLOOP_RELEASE_TOKEN (railway login / railway link?)" }
} finally {
  Pop-Location
}

$line = "PILOTBLOX_RELEASE_TOKEN=$token"
if ((Test-Path $envFile) -and (Select-String -Path $envFile -Pattern '^\s*PILOTBLOX_RELEASE_TOKEN\s*=' -Quiet)) {
  # Replace the old line; the rest of .env stays as it was (UTF-8, no BOM).
  $kept = @(Get-Content $envFile -Encoding utf8 | Where-Object { $_ -notmatch '^\s*PILOTBLOX_RELEASE_TOKEN\s*=' })
  [System.IO.File]::WriteAllLines($envFile, [string[]]($kept + $line), (New-Object System.Text.UTF8Encoding $false))
} else {
  Add-Content -Path $envFile -Value $line -Encoding ascii
}
Remove-Variable token
Write-Host "Release token set on Railway (DEVLOOP_RELEASE_TOKEN) and in .env (PILOTBLOX_RELEASE_TOKEN). Railway redeploys the server with it."
