# Turns the raw Codex art into Roblox-ready files:
#   assets/thumbnails/final/thumbN.png  1920x1080, optional title on top
#   assets/thumbnails/final/icon.png     512x512
# Usage: powershell -File tools/make-thumbnails.ps1 [-Title "GAME NAME"] [-Subtitle "..."]
param(
	[string]$Title = "",
	[string]$Subtitle = ""
)
Add-Type -AssemblyName System.Drawing

$root = Resolve-Path (Join-Path $PSScriptRoot "..")
$raw = Join-Path $root "assets\thumbnails\raw"
$final = Join-Path $root "assets\thumbnails\final"
New-Item -ItemType Directory -Force $final | Out-Null

function Get-CoverBitmap([string]$path, [int]$width, [int]$height) {
	$src = [System.Drawing.Image]::FromFile($path)
	$scale = [Math]::Max($width / $src.Width, $height / $src.Height)
	$w = [int]($src.Width * $scale)
	$h = [int]($src.Height * $scale)
	$bmp = New-Object System.Drawing.Bitmap $width, $height
	$g = [System.Drawing.Graphics]::FromImage($bmp)
	$g.InterpolationMode = "HighQualityBicubic"
	$g.SmoothingMode = "AntiAlias"
	# Keep the top of the image (title area) and center horizontally.
	$g.DrawImage($src, [int](($width - $w) / 2), 0, $w, $h)
	$src.Dispose()
	return @($bmp, $g)
}

function Draw-OutlinedText($g, [string]$text, [float]$size, [float]$centerX, [float]$top, $fill1, $fill2, [float]$outline) {
	$family = New-Object System.Drawing.FontFamily "Arial Black"
	$format = New-Object System.Drawing.StringFormat
	$format.Alignment = "Center"
	$path = New-Object System.Drawing.Drawing2D.GraphicsPath
	$path.AddString($text, $family, [int][System.Drawing.FontStyle]::Bold, $size, (New-Object System.Drawing.PointF $centerX, $top), $format)

	# Drop shadow
	$shadowPath = $path.Clone()
	$matrix = New-Object System.Drawing.Drawing2D.Matrix
	$matrix.Translate(0, $size * 0.08)
	$shadowPath.Transform($matrix)
	$shadowPen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(160, 0, 0, 0)), ($outline * 1.4)
	$shadowPen.LineJoin = "Round"
	$g.DrawPath($shadowPen, $shadowPath)

	$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 20, 10, 40)), $outline
	$pen.LineJoin = "Round"
	$g.DrawPath($pen, $path)
	$bounds = $path.GetBounds()
	$brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush $bounds, $fill1, $fill2, 90
	$g.FillPath($brush, $path)
}

$thumbs = Get-ChildItem $raw -Filter "thumb*.png" | Sort-Object Name
foreach ($file in $thumbs) {
	$bmp, $g = Get-CoverBitmap $file.FullName 1920 1080
	if ($Title -ne "") {
		$yellow = [System.Drawing.Color]::FromArgb(255, 255, 236, 80)
		$orange = [System.Drawing.Color]::FromArgb(255, 255, 140, 0)
		Draw-OutlinedText $g $Title 150 960 30 $yellow $orange 26
		if ($Subtitle -ne "") {
			$white = [System.Drawing.Color]::White
			$pink = [System.Drawing.Color]::FromArgb(255, 255, 170, 220)
			Draw-OutlinedText $g $Subtitle 70 960 215 $white $pink 16
		}
	}
	$out = Join-Path $final $file.Name
	$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
	$g.Dispose()
	$bmp.Dispose()
	Write-Output $out
}

$iconRaw = Join-Path $raw "icon.png"
if (Test-Path $iconRaw) {
	$bmp, $g = Get-CoverBitmap $iconRaw 512 512
	$out = Join-Path $final "icon.png"
	$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
	$g.Dispose()
	$bmp.Dispose()
	Write-Output $out
}
