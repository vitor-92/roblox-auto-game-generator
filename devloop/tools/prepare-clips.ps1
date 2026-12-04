$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$runtime = "v24.18.0"
$cache = Join-Path $root "target/pilotblox-clips-runtime"
$files = Join-Path $root "app/src-tauri/resources/clips-runtime"
$archive = "node-$runtime-win-x64.zip"
New-Item -ItemType Directory -Force $cache, $files | Out-Null
if (!(Test-Path (Join-Path $cache $archive))) {
  curl.exe --fail --silent --show-error --location --retry 2 "https://nodejs.org/dist/$runtime/$archive" --output (Join-Path $cache $archive)
  if ($LASTEXITCODE -ne 0) { throw "Node runtime download failed" }
}
if (!(Test-Path (Join-Path $cache "SHASUMS256.txt"))) {
  curl.exe --fail --silent --show-error --location "https://nodejs.org/dist/$runtime/SHASUMS256.txt" --output (Join-Path $cache "SHASUMS256.txt")
  if ($LASTEXITCODE -ne 0) { throw "Node runtime checksums were unavailable" }
}
$line = Get-Content (Join-Path $cache "SHASUMS256.txt") | Where-Object { $_.EndsWith("  $archive") } | Select-Object -First 1
$expected = ($line -split "\s+")[0]
if ((Get-FileHash (Join-Path $cache $archive)).Hash -ne $expected) { throw "Node runtime checksum failed" }
$runtimeDir = Join-Path $cache "node-$runtime-win-x64"
if (!(Test-Path (Join-Path $runtimeDir "node.exe"))) {
  Expand-Archive -LiteralPath (Join-Path $cache $archive) -DestinationPath $cache -Force
}
Copy-Item (Join-Path $runtimeDir "node.exe") (Join-Path $files "node.exe") -Force
Copy-Item (Join-Path $runtimeDir "LICENSE") (Join-Path $files "NODE-LICENSE.txt") -Force

# FFmpeg for the automatic clips: BtbN's LGPL shared build of the 8.1 release
# branch (no GPL parts, so no libx264; the worker encodes with Windows' own
# h264_mf). BtbN rebuilds "latest" daily, so the archive is checked against
# the checksum list of the same release and cached; delete the cache to update.
$ffmpegName = "ffmpeg-n8.1-latest-win64-lgpl-shared-8.1"
$ffmpegZip = Join-Path $cache "$ffmpegName.zip"
$ffmpegSums = Join-Path $cache "ffmpeg-checksums.sha256"
$ffmpegRelease = "https://github.com/BtbN/FFmpeg-Builds/releases/download/latest"
if (!(Test-Path $ffmpegZip) -or !(Test-Path $ffmpegSums)) {
  curl.exe --fail --silent --show-error --location --retry 2 "$ffmpegRelease/checksums.sha256" --output $ffmpegSums
  if ($LASTEXITCODE -ne 0) { throw "FFmpeg checksums were unavailable" }
  curl.exe --fail --silent --show-error --location --retry 2 "$ffmpegRelease/$ffmpegName.zip" --output $ffmpegZip
  if ($LASTEXITCODE -ne 0) { throw "FFmpeg download failed" }
}
$line = Get-Content $ffmpegSums | Where-Object { $_.EndsWith("  $ffmpegName.zip") } | Select-Object -First 1
if (!$line -or (Get-FileHash $ffmpegZip).Hash -ne ($line -split "\s+")[0]) {
  Remove-Item $ffmpegZip, $ffmpegSums -ErrorAction SilentlyContinue
  throw "FFmpeg checksum failed; run again to download a fresh copy"
}
$ffmpegDir = Join-Path $cache $ffmpegName
if (!(Test-Path (Join-Path $ffmpegDir "bin/ffmpeg.exe"))) {
  Expand-Archive -LiteralPath $ffmpegZip -DestinationPath $cache -Force
}
$ffmpegFiles = Join-Path $files "ffmpeg"
Remove-Item -Recurse -Force $ffmpegFiles -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $ffmpegFiles | Out-Null
# ffplay is not needed; ffmpeg.exe links every remaining library, avdevice included.
Get-ChildItem (Join-Path $ffmpegDir "bin") -Include "ffmpeg.exe", "ffprobe.exe", "*.dll" -File -Recurse |
  Copy-Item -Destination $ffmpegFiles -Force
Copy-Item (Join-Path $ffmpegDir "LICENSE.txt") (Join-Path $ffmpegFiles "LICENSE.txt") -Force
Set-Content -Encoding utf8 (Join-Path $ffmpegFiles "SOURCE.txt") @"
FFmpeg 8.1 (LGPL v2.1 or later), shared build by BtbN/FFmpeg-Builds ($ffmpegName).
Source code: https://github.com/FFmpeg/FFmpeg/tree/release/8.1
Build scripts: https://github.com/BtbN/FFmpeg-Builds
SHA-256 of the archive: $((Get-FileHash $ffmpegZip).Hash)
"@

$platform = Join-Path (Split-Path -Parent $root) "platform"
if (!(Test-Path (Join-Path $platform "node_modules/esbuild"))) {
  npm --prefix $platform ci --no-audit --no-fund
  if ($LASTEXITCODE -ne 0) { throw "Clips dependencies failed to install" }
}
node (Join-Path $PSScriptRoot "bundle-clips.mjs")
if ($LASTEXITCODE -ne 0) { throw "Clips runtime build failed" }
