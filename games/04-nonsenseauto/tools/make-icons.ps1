# Generates simple 512x512 PNG icons for game passes and developer products.
# Usage: powershell -ExecutionPolicy Bypass -File tools/make-icons.ps1
Add-Type -AssemblyName System.Drawing

$out = Join-Path $PSScriptRoot "..\assets\icons"
New-Item -ItemType Directory -Force $out | Out-Null

$icons = @(
	@{ Name = "VIP"; Text = "VIP"; Sub = "2x"; From = "#FFD23C"; To = "#FF8A00" },
	@{ Name = "AutoCollect"; Text = "AUTO"; Sub = "`$`$`$"; From = "#4CD964"; To = "#0A8F3C" },
	@{ Name = "ExtraPedestals"; Text = "+5"; Sub = "SLOTS"; From = "#5AC8FA"; To = "#0060C0" },
	@{ Name = "QuickBuy"; Text = "FAST"; Sub = "BUY"; From = "#FF5AA0"; To = "#B0005A" },
	@{ Name = "CoinsSmall"; Text = "`$"; Sub = "BAG"; From = "#FFE680"; To = "#E0A800" },
	@{ Name = "CoinsMedium"; Text = "`$`$"; Sub = "VAULT"; From = "#FFD23C"; To = "#C07800" },
	@{ Name = "CoinsLarge"; Text = "`$`$`$"; Sub = "MOUNTAIN"; From = "#FFC000"; To = "#A04000" },
	@{ Name = "Boost15"; Text = "2x"; Sub = "15 MIN"; From = "#B060FF"; To = "#5000B0" },
	@{ Name = "DoubleOffline"; Text = "2x"; Sub = "OFFLINE"; From = "#60A0FF"; To = "#2030A0" },
	@{ Name = "StarterPack"; Text = "START"; Sub = "PACK"; From = "#FF6060"; To = "#A00020" }
)

foreach ($icon in $icons) {
	$bmp = New-Object System.Drawing.Bitmap 512, 512
	$g = [System.Drawing.Graphics]::FromImage($bmp)
	$g.SmoothingMode = "AntiAlias"
	$g.TextRenderingHint = "AntiAliasGridFit"
	$rect = New-Object System.Drawing.Rectangle 0, 0, 512, 512
	$from = [System.Drawing.ColorTranslator]::FromHtml($icon.From)
	$to = [System.Drawing.ColorTranslator]::FromHtml($icon.To)
	$brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $from, $to, 45
	$g.FillRectangle($brush, $rect)

	$format = New-Object System.Drawing.StringFormat
	$format.Alignment = "Center"
	$format.LineAlignment = "Center"

	$size = if ($icon.Text.Length -le 2) { 230 } elseif ($icon.Text.Length -le 3) { 170 } else { 120 }
	$font = New-Object System.Drawing.Font "Arial Black", $size, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
	$shadow = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(140, 0, 0, 0))
	$white = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::White)
	$main = New-Object System.Drawing.RectangleF 0, 20, 512, 360
	$mainShadow = New-Object System.Drawing.RectangleF 8, 28, 512, 360
	$g.DrawString($icon.Text, $font, $shadow, $mainShadow, $format)
	$g.DrawString($icon.Text, $font, $white, $main, $format)

	$subFont = New-Object System.Drawing.Font "Arial Black", 64, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
	$sub = New-Object System.Drawing.RectangleF 0, 360, 512, 120
	$g.DrawString($icon.Sub, $subFont, $white, $sub, $format)

	$path = Join-Path $out ($icon.Name + ".png")
	$bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
	$g.Dispose()
	$bmp.Dispose()
	Write-Output $path
}
