# Fills a game's page from games/<slot>/page.json: name and description,
# their translations, the icon and the gallery thumbnails, and optionally
# makes the experience public.
#
# Usage: ./scripts/game-page.ps1 06-bait-buddy [-Public] [-SkipImages]
#    or: ./scripts/game-page.ps1 -Folder <game folder> -Universe <id> -Place <id> [-Public]
#        for a game made outside games/ (a PilotBlox project); page.json and
#        its images are read from that folder.
#
# Open Cloud with ROBLOX_API_KEY does the images (asset:read/write). Name,
# description, translations and going public use ROBLOX_COOKIE (Open Cloud
# keeps those read-only), which the user allowed for the game page on
# 2026-11-19. The cookie is never printed or logged.
# The maturity questionnaire has no API: it stays in the Creator Dashboard.
param(
    [string]$Slot,
    [string]$Folder,
    [int64]$Universe,
    [int64]$Place,
    [switch]$Public,
    [switch]$SkipImages
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

function Read-EnvValue([string]$Name) {
    $value = [Environment]::GetEnvironmentVariable($Name)
    if (-not $value -and (Test-Path "$root/.env")) {
        $line = Get-Content "$root/.env" | Where-Object { $_ -match "^\s*$Name\s*=" } | Select-Object -First 1
        if ($line) { $value = ($line -replace "^\s*$Name\s*=\s*", '').Trim().Trim('"', "'") }
    }
    return $value
}
$apiKey = Read-EnvValue 'ROBLOX_API_KEY'
if (-not $apiKey) { throw 'ROBLOX_API_KEY is not set (environment or .env).' }

if ($Folder) {
    if (-not $Universe -or -not $Place) { throw 'With -Folder, give -Universe and -Place too.' }
    $gameDir = (Resolve-Path $Folder).Path
    $universe = $Universe
    $place = $Place
} else {
    if (-not $Slot) { throw 'Give a slot (games/<slot>) or -Folder with -Universe and -Place.' }
    $slots = (Get-Content "$root/portfolio/slots.json" -Raw | ConvertFrom-Json).slots
    $entry = $slots | Where-Object { $_.slot -eq $Slot } | Select-Object -First 1
    if (-not $entry) { throw "No slot $Slot in portfolio/slots.json." }
    $gameDir = "$root/games/$Slot"
    $universe = $entry.universeId
    $place = $entry.placeId
}
$page = Get-Content "$gameDir/page.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$gameName = if ($entry) { $entry.game } else { $page.name }

Add-Type -AssemblyName System.Net.Http
$api = New-Object System.Net.Http.HttpClient
$api.DefaultRequestHeaders.Add('x-api-key', $apiKey)

function Read-Body($response, [string]$what) {
    $body = $response.Content.ReadAsStringAsync().Result
    if (-not $response.IsSuccessStatusCode) { throw "$what failed (HTTP $([int]$response.StatusCode)): $body" }
    return $body
}
function Json-Content($object) {
    $json = $object | ConvertTo-Json -Depth 6 -Compress
    return New-Object System.Net.Http.StringContent($json, [System.Text.Encoding]::UTF8, 'application/json')
}
function Request-Part($object) {
    $content = Json-Content $object
    $form = New-Object System.Net.Http.MultipartFormDataContent
    $form.Add($content, 'request')
    return , $form # the comma keeps PowerShell from unrolling the multipart content
}
function Send-Patch([string]$uri, $content) {
    $request = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::new('PATCH'), $uri)
    $request.Content = $content
    return $api.SendAsync($request).Result
}

# Asset updates answer with an operation; wait for it and surface its errors.
function Wait-Operation([string]$body, [string]$what) {
    $operation = $body | ConvertFrom-Json
    for ($try = 0; $try -lt 30 -and $operation.path -and -not $operation.done; $try++) {
        Start-Sleep -Seconds 2
        $operation = (Read-Body ($api.GetAsync("https://apis.roblox.com/assets/v1/$($operation.path)").Result) "Poll $what") | ConvertFrom-Json
    }
    if ($operation.error) { throw "$what failed: $($operation.metadata | ConvertTo-Json -Depth 8 -Compress)" }
}

$info = (Read-Body ($api.GetAsync("https://apis.roblox.com/cloud/v2/universes/$universe").Result) 'Read universe') | ConvertFrom-Json
$userId = ($info.user -replace '^users/', '')

# Upload one PNG as an image asset and wait for its asset id.
function Upload-Image([string]$file, [string]$name) {
    $form = Request-Part @{
        assetType = 'Image'
        displayName = $name
        description = $name
        # Icons and thumbnails must be Open Use images.
        creationContext = @{ creator = @{ userId = $userId }; assetPrivacy = 'OpenUse' }
    }
    $bytes = [System.IO.File]::ReadAllBytes($file)
    $fileContent = New-Object System.Net.Http.ByteArrayContent(, $bytes)
    $fileContent.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::Parse('image/png')
    $form.Add($fileContent, 'fileContent', [System.IO.Path]::GetFileName($file))
    $operation = (Read-Body ($api.PostAsync('https://apis.roblox.com/assets/v1/assets', $form).Result) "Upload $name") | ConvertFrom-Json
    $path = $operation.path
    for ($try = 0; $try -lt 40; $try++) {
        if ($operation.done) { break }
        Start-Sleep -Seconds 2
        $operation = (Read-Body ($api.GetAsync("https://apis.roblox.com/assets/v1/$path").Result) "Poll $name") | ConvertFrom-Json
    }
    if (-not $operation.done) { throw "Upload $name did not finish." }
    $assetId = $operation.response.assetId
    Write-Host "image   $name = $assetId"
    return $assetId
}

# Icon and gallery thumbnails (fields of the start place asset).
if (-not $SkipImages) {
    $iconId = Upload-Image "$gameDir/$($page.icon)" "$gameName icon"
    Wait-Operation (Read-Body (Send-Patch "https://apis.roblox.com/assets/v1/assets/$place`?updateMask=icon" (Request-Part @{ assetId = "$place"; icon = "assets/$iconId" })) 'Set icon') 'Set icon'
    Write-Host 'icon set'

    $previews = @()
    $index = 0
    foreach ($thumb in $page.thumbnails) {
        $index++
        $id = Upload-Image "$gameDir/$($thumb.file)" "$gameName thumbnail $index"
        $previews += @{ asset = "assets/$id"; altText = $thumb.altText }
    }
    Wait-Operation (Read-Body (Send-Patch "https://apis.roblox.com/assets/v1/assets/$place`?updateMask=previews" (Request-Part @{ assetId = "$place"; previews = $previews })) 'Set thumbnails') 'Set thumbnails'
    Write-Host "thumbnails set ($index)"
}

# Translations of name and description: web endpoints with the cookie.
$cookieSession = $null
function Invoke-WithCookie([string]$Method, [string]$Uri, $Body) {
    if (-not $script:cookieSession) {
        $cookieValue = Read-EnvValue 'ROBLOX_COOKIE'
        if (-not $cookieValue) { throw 'ROBLOX_COOKIE is not set (environment or .env).' }
        $session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
        $session.Cookies.Add((New-Object System.Net.Cookie('.ROBLOSECURITY', $cookieValue, '/', '.roblox.com')))
        $script:cookieSession = $session
    }
    # Assigned directly: an `if` expression would unroll the byte array.
    $bytes = $null
    if ($null -ne $Body) {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $Body -Depth 6 -Compress))
    }
    $headers = @{}
    for ($attempt = 0; $attempt -lt 2; $attempt++) {
        try {
            return Invoke-RestMethod -Method $Method -Uri $Uri -WebSession $script:cookieSession -Headers $headers `
                -ContentType 'application/json; charset=utf-8' -Body $bytes
        } catch {
            $response = $_.Exception.Response
            $token = if ($response) { $response.Headers['x-csrf-token'] } else { $null }
            if ($attempt -eq 0 -and $token) { $headers['x-csrf-token'] = $token; continue }
            $status = if ($response) { [int]$response.StatusCode } else { 'no response' }
            throw "$Method $Uri failed ($status): $($_.ErrorDetails.Message)"
        }
    }
}

# Name and description (Open Cloud answers 200 but keeps them read-only),
# then the experience goes public when asked.
Invoke-WithCookie 'PATCH' "https://develop.roblox.com/v2/universes/$universe/configuration" @{ name = $page.name; description = $page.description } | Out-Null
Write-Host 'name and description set'
if ($Public) {
    Invoke-WithCookie 'POST' "https://develop.roblox.com/v1/universes/$universe/activate" $null | Out-Null
    Write-Host 'experience activated (public)'
}

if ($page.translations) {
    # Short language codes (en, pt, es); each must be turned on for the game first.
    $languages = @($page.translations | ForEach-Object { @{ languageCodeType = 'Language'; languageCode = $_.languageCode; delete = $false } })
    Invoke-WithCookie 'PATCH' "https://gameinternationalization.roblox.com/v1/supported-languages/games/$universe" $languages | Out-Null
    # This endpoint fails (500) on emoji and on several languages in one
    # request, so emoji become bullets and each language goes on its own.
    $emoji = [regex]'[\uD800-\uDBFF][\uDC00-\uDFFF]️?'
    foreach ($translation in $page.translations) {
        $item = @{
            languageCode = $translation.languageCode
            name = $emoji.Replace($translation.name, '').Trim()
            description = $emoji.Replace($translation.description, '•')
        }
        # Right after a universe update it can answer 500 for a few seconds.
        for ($try = 1; $try -le 4; $try++) {
            try {
                Invoke-WithCookie 'PATCH' "https://gameinternationalization.roblox.com/v1/name-description/games/$universe" @{ data = @($item) } | Out-Null
                break
            } catch {
                if ($try -eq 4) { throw }
                Start-Sleep -Seconds (3 * $try)
            }
        }
        Write-Host "translation set: $($translation.languageCode)"
    }
}

$final = (Read-Body ($api.GetAsync("https://apis.roblox.com/cloud/v2/universes/$universe").Result) 'Read universe') | ConvertFrom-Json
$placeAsset = (Read-Body ($api.GetAsync("https://apis.roblox.com/assets/v1/assets/$place`?readMask=icon,previews").Result) 'Read place asset') | ConvertFrom-Json
Write-Host "now: '$($final.displayName)' visibility=$($final.visibility) ageRating=$($final.ageRating) description=$($final.description.Length) chars icon=$($placeAsset.icon) previews=$(@($placeAsset.previews).Count)"
