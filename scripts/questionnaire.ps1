# The Maturity & Compliance questionnaire of a game, through the Creator
# Hub's own (undocumented) endpoints with ROBLOX_COOKIE, which the user
# allowed for this on 2026-11-19. The cookie is never printed or logged.
#
#   ./scripts/questionnaire.ps1 06-bait-buddy fetch
#       writes games/<slot>/questionnaire.questions.json (questions, options, ids)
#   ./scripts/questionnaire.ps1 06-bait-buddy preview
#   ./scripts/questionnaire.ps1 06-bait-buddy submit
#       read games/<slot>/questionnaire.answers.json ({ "<question id>": "<option id>" }),
#       validate them, show the age rating Roblox would give, and (submit) file them.
#   ./scripts/questionnaire.ps1 -Folder <game folder> -Universe <id> <mode>
#       the same for a game made outside games/ (files in that folder).
param(
    [string]$Slot,
    [Parameter(Mandatory = $true)][ValidateSet('fetch', 'preview', 'submit')][string]$Mode,
    [string]$Folder,
    [int64]$Universe
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$base = 'https://apis.roblox.com/experience-questionnaire/v1'

$cookieValue = $env:ROBLOX_COOKIE
if (-not $cookieValue -and (Test-Path "$root/.env")) {
    $line = Get-Content "$root/.env" | Where-Object { $_ -match '^\s*ROBLOX_COOKIE\s*=' } | Select-Object -First 1
    if ($line) { $cookieValue = ($line -replace '^\s*ROBLOX_COOKIE\s*=\s*', '').Trim().Trim('"', "'") }
}
if (-not $cookieValue) { throw 'ROBLOX_COOKIE is not set (environment or .env).' }
$session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
$session.Cookies.Add((New-Object System.Net.Cookie('.ROBLOSECURITY', $cookieValue, '/', '.roblox.com')))
$csrf = @{}

function Invoke-Hub([string]$Method, [string]$Uri, $Body) {
    $bytes = $null
    if ($null -ne $Body) {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $Body -Depth 10 -Compress))
    }
    for ($attempt = 0; $attempt -lt 2; $attempt++) {
        try {
            return Invoke-RestMethod -Method $Method -Uri $Uri -WebSession $session -Headers $script:csrf `
                -ContentType 'application/json; charset=utf-8' -Body $bytes
        } catch {
            $response = $_.Exception.Response
            $token = if ($response) { $response.Headers['x-csrf-token'] } else { $null }
            if ($attempt -eq 0 -and $token) { $script:csrf['x-csrf-token'] = $token; continue }
            $status = if ($response) { [int]$response.StatusCode } else { 'no response' }
            throw "$Method $Uri failed ($status): $($_.ErrorDetails.Message)"
        }
    }
}

$slots = (Get-Content "$root/portfolio/slots.json" -Raw | ConvertFrom-Json).slots
if ($Folder) {
    if (-not $Universe) { throw 'With -Folder, give -Universe too.' }
    $gameDir = (Resolve-Path $Folder).Path
    $universe = $Universe
} else {
    $gameDir = "$root/games/$Slot"
    $universe = ($slots | Where-Object { $_.slot -eq $Slot } | Select-Object -First 1).universeId
    if (-not $universe) { throw "No universeId for $Slot." }
}

$questionnaireId = (Invoke-Hub 'GET' "$base/questionnaires/$universe/latest" $null).questionnaireId
$questionnaire = (Invoke-Hub 'GET' "$base/questionnaires/$questionnaireId`?localeCode=en_us" $null).questionnaire

if ($Mode -eq 'fetch') {
    # Each question once, in the order Roblox asks them; an option lists the
    # ids of the questions that follow when it is picked. Roblox repeats
    # follow-ups under many branches, so a nested copy would be huge.
    $script:byId = [ordered]@{}
    function Collect($question) {
        if ($script:byId.Contains($question.id)) { return }
        $script:byId[$question.id] = $null
        $options = @()
        foreach ($option in @($question.options)) {
            $children = @(@($option.childQuestions) + @($option.childSections | ForEach-Object { $_.questions }) | Where-Object { $_ })
            foreach ($child in $children) { Collect $child }
            $options += [ordered]@{ id = $option.id; text = "$($option.text)".Trim(); followUps = @($children | ForEach-Object { $_.id }) }
        }
        $script:byId[$question.id] = [ordered]@{ id = $question.id; text = "$($question.text)".Trim(); type = $question.type; options = $options }
    }
    $first = @()
    foreach ($section in @($questionnaire.sections)) {
        foreach ($question in @($section.questions)) { $first += $question.id; Collect $question }
    }
    $out = [ordered]@{ questionnaireId = $questionnaireId; first = $first; questions = @($script:byId.Values) }
    $path = "$gameDir/questionnaire.questions.json"
    ConvertTo-Json -InputObject $out -Depth 30 | Set-Content $path -Encoding UTF8
    # Everything Roblox sent, for questions this flat list does not show.
    ConvertTo-Json -InputObject $questionnaire -Depth 40 | Set-Content "$gameDir/questionnaire.raw.json" -Encoding UTF8
    Write-Host "questions written to $gameDir/questionnaire.questions.json ($($script:byId.Count) questions)"
    return
}

$answersFile = Get-Content "$gameDir/questionnaire.answers.json" -Raw -Encoding UTF8 | ConvertFrom-Json
# Each answer's value is JSON text: an option id ("\"id\"") or, for
# check-box questions, a list of option ids ("[\"a\",\"b\"]").
$answers = @($answersFile.answers.PSObject.Properties | ForEach-Object {
    $value = if ($_.Value -is [System.Array]) {
        ConvertTo-Json -InputObject @([string[]]$_.Value) -Compress
    } else {
        ConvertTo-Json -InputObject ([string]$_.Value) -Compress
    }
    @{ questionId = $_.Name; value = $value }
})
$response = @{ answers = $answers }

$check = Invoke-Hub 'POST' "$base/responses/validate" @{ questionnaireId = $questionnaireId; response = $response }
if (-not $check.isValid) { throw "Answers are not valid: $(ConvertTo-Json -InputObject $check.failures -Depth 10 -Compress)" }
Write-Host "valid ($($answers.Count) answers)"

$preview = Invoke-Hub 'POST' "$base/responses/preview?localeCode=en_us" @{ universeId = [int64]$universe; questionnaireId = $questionnaireId; response = $response }
$previewText = ConvertTo-Json -InputObject $preview -Depth 12 -Compress
$found = [regex]::Matches($previewText, '"displayName":"([^"]*)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
Write-Host "labels in the preview: $($found -join ' | ')"
Write-Host "preview: $($previewText.Substring(0, [Math]::Min(2500, $previewText.Length)))"
if ($preview.disableSubmitButton) { throw 'Roblox disables submitting these answers (disableSubmitButton).' }

if ($Mode -eq 'submit') {
    $latest = (Invoke-Hub 'GET' "$base/questionnaires/$universe/latest" $null).questionnaireId
    if ($latest -ne $questionnaireId) { throw 'The questionnaire changed while answering; fetch again.' }
    $filed = Invoke-Hub 'POST' "$base/responses/$universe/submissions" @{ questionnaireId = $questionnaireId; response = $response }
    Write-Host "submitted: $($filed.submissionId)"
}
