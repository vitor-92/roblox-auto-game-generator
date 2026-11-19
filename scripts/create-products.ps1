# Creates a game's developer products through Open Cloud (API key, never the
# account cookie) from games/<slot>/products.json and writes their ids to
# games/<slot>/products.ids.json. Products that already exist with the same
# name are reused, so running it twice creates nothing new.
#
# Usage: ./scripts/create-products.ps1 06-bait-buddy
# Requires: ROBLOX_API_KEY (environment or .env) with developer-product
# read and write on the game's universe. Creating products costs nothing;
# prices are what players pay.
param(
    [Parameter(Mandatory = $true)][string]$Slot
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

if (-not $env:ROBLOX_API_KEY -and (Test-Path "$root/.env")) {
    $line = Get-Content "$root/.env" | Where-Object { $_ -match '^\s*ROBLOX_API_KEY\s*=' } | Select-Object -First 1
    if ($line) { $env:ROBLOX_API_KEY = ($line -replace '^\s*ROBLOX_API_KEY\s*=\s*', '').Trim().Trim('"', "'") }
}
if (-not $env:ROBLOX_API_KEY) { throw 'ROBLOX_API_KEY is not set (environment or .env).' }

$slots = (Get-Content "$root/portfolio/slots.json" -Raw | ConvertFrom-Json).slots
$entry = $slots | Where-Object { $_.slot -eq $Slot } | Select-Object -First 1
if (-not $entry -or -not $entry.universeId) { throw "No universeId for slot $Slot in portfolio/slots.json." }
$universe = $entry.universeId
$catalog = Get-Content "$root/games/$Slot/products.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$base = "https://apis.roblox.com/developer-products/v2/universes/$universe/developer-products"

Add-Type -AssemblyName System.Net.Http
$client = New-Object System.Net.Http.HttpClient
$client.DefaultRequestHeaders.Add('x-api-key', $env:ROBLOX_API_KEY)

function Read-Response($response) {
    $body = $response.Content.ReadAsStringAsync().Result
    if (-not $response.IsSuccessStatusCode) {
        throw "HTTP $([int]$response.StatusCode): $body"
    }
    return $body
}

# Products that already exist, by name.
$existing = @{}
$token = ''
do {
    $url = "$base/creator?pageSize=50" + $(if ($token) { "&pageToken=$token" } else { '' })
    $page = Read-Response ($client.GetAsync($url).Result) | ConvertFrom-Json
    foreach ($product in $page.developerProducts) { $existing[$product.name] = $product.productId }
    $token = $page.nextPageToken
} while ($token)

$ids = [ordered]@{}
foreach ($item in $catalog) {
    if ($existing.ContainsKey($item.name)) {
        $ids[$item.key] = [int64]$existing[$item.name]
        Write-Host "exists  $($item.key) = $($ids[$item.key])"
        continue
    }
    $form = New-Object System.Net.Http.MultipartFormDataContent
    $form.Add((New-Object System.Net.Http.StringContent($item.name)), 'name')
    $form.Add((New-Object System.Net.Http.StringContent($item.description)), 'description')
    $form.Add((New-Object System.Net.Http.StringContent([string]$item.price)), 'price')
    $form.Add((New-Object System.Net.Http.StringContent('true')), 'isForSale')
    $created = Read-Response ($client.PostAsync($base, $form).Result) | ConvertFrom-Json
    $ids[$item.key] = [int64]$created.productId
    Write-Host "created $($item.key) = $($ids[$item.key])"
    Start-Sleep -Milliseconds 400 # 3 requests per second at most
}

$ids | ConvertTo-Json | Set-Content "$root/games/$Slot/products.ids.json" -Encoding UTF8
Write-Host "wrote games/$Slot/products.ids.json"
