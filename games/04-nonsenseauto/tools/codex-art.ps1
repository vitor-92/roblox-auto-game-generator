# Runs Codex (bundled with the VS Code extension) to generate one marketing image.
# Usage: powershell -File tools/codex-art.ps1 -Name thumb1 -Prompt "..."
param(
	[Parameter(Mandatory = $true)][string]$Name,
	[Parameter(Mandatory = $true)][string]$Prompt
)

$codex = Get-ChildItem "$env:USERPROFILE\.vscode\extensions" -Directory -Filter "openai.chatgpt-*" |
	Sort-Object Name -Descending | Select-Object -First 1 |
	ForEach-Object { Join-Path $_.FullName "bin\windows-x86_64\codex.exe" }
$root = Resolve-Path (Join-Path $PSScriptRoot "..")
$out = "assets/thumbnails/raw/$Name.png"
$reference = "assets/thumbnails/raw/reference_ingame.jpg"

$full = @"
Use your image generation tool to create ONE image, then save it as PNG at exactly this path (relative to the repo root): $out
Do not modify any other file. When done, reply only with the saved path.

Style reference: the attached screenshot is the actual game (Roblox, blocky low-poly, bright pastel plots, a dark conveyor belt with neon yellow rails, cute googly-eyed object characters on white pedestals).

Hard rules:
- NO text, letters, numbers or logos anywhere in the image (title is added later).
- Only the ORIGINAL characters described here. Do not draw any existing internet meme characters (no shark with sneakers, no crocodile bomber plane, no wooden log with a bat, no ballerina with a coffee cup head, no banana monkey). No Roblox logo, no brands.
- Roblox game thumbnail look: extremely saturated colors, strong contrast, big readable shapes, dramatic lighting, sense of hype and chaos, kid-friendly.

Image:
$Prompt
"@

Set-Location $root
# Prompt goes through stdin ("-"): -i accepts several files and would swallow a positional prompt.
$full | & $codex exec --sandbox workspace-write -i $reference -
if (Test-Path $out) { Write-Output "OK $out" } else { Write-Output "MISSING $out" }
