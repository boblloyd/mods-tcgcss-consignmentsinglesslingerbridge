# Renders assets/nexus-banner.png (1920x1080, 16:9 for the Nexus Mods main image).
# Usage: powershell -ExecutionPolicy Bypass -File .\assets\make-banner.ps1
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$W = 1920; $H = 1080
$out = Join-Path $PSScriptRoot 'nexus-banner.png'

function C([string]$hex, [int]$a = 255) {
    $h = $hex.TrimStart('#')
    [System.Drawing.Color]::FromArgb($a, [Convert]::ToInt32($h.Substring(0,2),16), [Convert]::ToInt32($h.Substring(2,2),16), [Convert]::ToInt32($h.Substring(4,2),16))
}
$gold  = C '#F2B84B'; $goldDk  = C '#B9832A'
$coral = C '#F26B5B'; $coralDk = C '#A8423A'
$teal  = C '#4FD1C5'; $cream   = C '#F4EBDD'
$ink   = C '#0E1B26'

function RoundRect([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $p.AddArc($x, $y, $d, $d, 180, 90)
    $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure()
    $p
}

$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'
$g.TextRenderingHint = 'AntiAliasGridFit'
$g.InterpolationMode = 'HighQualityBicubic'

# Background: deep gradient with a faint diagonal felt pattern.
$bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Object System.Drawing.Point 0,0), (New-Object System.Drawing.Point 0,$H), (C '#0F1F2C'), (C '#1C3B4C')
$g.FillRectangle($bg, 0, 0, $W, $H)
$hatch = New-Object System.Drawing.Pen (C '#FFFFFF' 10), 2
for ($i = -$H; $i -lt $W; $i += 36) { $g.DrawLine($hatch, $i, $H, $i + $H, 0) }
$glow = New-Object System.Drawing.Drawing2D.GraphicsPath
$glow.AddEllipse(360, 60, 1200, 760)
$pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush $glow
$pgb.CenterColor = C '#4FD1C5' 46
$pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 79, 209, 197))
$g.FillPath($pgb, $glow)

# A single trading card, drawn centred on (cx, cy) and rotated.
function Draw-Card([float]$cx, [float]$cy, [float]$angle, $face, $edge) {
    $state = $g.Save()
    $g.TranslateTransform($cx, $cy); $g.RotateTransform($angle)
    $cw = 190; $ch = 266
    $shadow = RoundRect (-$cw/2 + 10) (-$ch/2 + 14) $cw $ch 18
    $g.FillPath((New-Object System.Drawing.SolidBrush (C '#000000' 90)), $shadow)
    $body = RoundRect (-$cw/2) (-$ch/2) $cw $ch 18
    $g.FillPath((New-Object System.Drawing.SolidBrush $face), $body)
    $g.DrawPath((New-Object System.Drawing.Pen $edge, 6), $body)
    $art = RoundRect (-$cw/2 + 20) (-$ch/2 + 22) ($cw - 40) 130 10
    $g.FillPath((New-Object System.Drawing.SolidBrush (C '#0E1B26' 200)), $art)
    # Star emblem in the art box.
    $pts = for ($k = 0; $k -lt 10; $k++) {
        $r = if ($k % 2) { 20 } else { 46 }
        $a = [Math]::PI * (-90 + 36 * $k) / 180
        New-Object System.Drawing.PointF ([float]($r * [Math]::Cos($a))), ([float](-$ch/2 + 87 + $r * [Math]::Sin($a)))
    }
    $g.FillPolygon((New-Object System.Drawing.SolidBrush $face), [System.Drawing.PointF[]]$pts)
    $lineBrush = New-Object System.Drawing.SolidBrush (C '#0E1B26' 150)
    $g.FillRectangle($lineBrush, -$cw/2 + 22, 30, $cw - 44, 14)
    $g.FillRectangle($lineBrush, -$cw/2 + 22, 58, $cw - 80, 14)
    $g.FillRectangle($lineBrush, -$cw/2 + 22, 86, $cw - 60, 14)
    $g.Restore($state)
}

# Shift the whole illustration so it sits centred above the title.
$artState = $g.Save()
$g.TranslateTransform(-95, -15)

# Left: a fanned hand of singles (gold).
Draw-Card 470 390 -16 $goldDk $ink
Draw-Card 560 370 -2 (C '#D99E3A') $ink
Draw-Card 650 385 13 $gold $ink

# Right: a consignment table (coral) with empty, untouched slots.
$tx = 1240; $ty = 300; $tw = 460; $th = 190
$g.FillPath((New-Object System.Drawing.SolidBrush (C '#000000' 90)), (RoundRect ($tx + 12) ($ty + 16) $tw $th 22))
$legBrush = New-Object System.Drawing.SolidBrush $coralDk
$g.FillRectangle($legBrush, $tx + 40, $ty + $th - 10, 34, 150)
$g.FillRectangle($legBrush, $tx + $tw - 74, $ty + $th - 10, 34, 150)
$top = RoundRect $tx $ty $tw $th 22
$g.FillPath((New-Object System.Drawing.SolidBrush $coral), $top)
$g.DrawPath((New-Object System.Drawing.Pen $ink, 6), $top)
$dash = New-Object System.Drawing.Pen $ink, 5
$dash.DashStyle = 'Dash'
for ($s = 0; $s -lt 3; $s++) {
    $slot = RoundRect ($tx + 38 + $s * 136) ($ty + 34) 112 122 10
    $g.FillPath((New-Object System.Drawing.SolidBrush (C '#FFFFFF' 40)), $slot)
    $g.DrawPath($dash, $slot)
}
# Price tag hanging off the table edge.
$tag = New-Object System.Drawing.Drawing2D.GraphicsPath
$tag.AddPolygon([System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF ($tx + $tw - 20), ($ty + 150)),
    (New-Object System.Drawing.PointF ($tx + $tw + 40), ($ty + 150)),
    (New-Object System.Drawing.PointF ($tx + $tw + 70), ($ty + 190)),
    (New-Object System.Drawing.PointF ($tx + $tw + 40), ($ty + 230)),
    (New-Object System.Drawing.PointF ($tx + $tw - 20), ($ty + 230))))
$g.FillPath((New-Object System.Drawing.SolidBrush $cream), $tag)
$g.DrawPath((New-Object System.Drawing.Pen $ink, 5), $tag)
$g.FillEllipse((New-Object System.Drawing.SolidBrush $ink), $tx + $tw + 30, $ty + 182, 16, 16)

# Middle: a suspension bridge linking the two, with a teal deck.
$x0 = 760; $x1 = 1220; $deckY = 520; $peakY = 250
$cable = New-Object System.Drawing.Pen $cream, 10
$cable.StartCap = 'Round'; $cable.EndCap = 'Round'
$hanger = New-Object System.Drawing.Pen (C '#F4EBDD' 200), 4
$prev = $null
for ($t = 0.0; $t -le 1.0001; $t += 0.02) {
    $x = $x0 + ($x1 - $x0) * $t
    $y = (1 - $t) * (1 - $t) * $deckY + 2 * (1 - $t) * $t * ($peakY - ($deckY - $peakY)) + $t * $t * $deckY
    if ($prev) { $g.DrawLine($cable, $prev.X, $prev.Y, [float]$x, [float]$y) }
    if ([Math]::Abs(($t * 50) - [Math]::Round($t * 50)) -lt 0.001 -and ([int][Math]::Round($t * 50)) % 4 -eq 0 -and $t -gt 0.01 -and $t -lt 0.99) {
        $g.DrawLine($hanger, [float]$x, [float]$y, [float]$x, [float]$deckY)
    }
    $prev = New-Object System.Drawing.PointF ([float]$x), ([float]$y)
}
$g.FillPath((New-Object System.Drawing.SolidBrush $teal), (RoundRect ($x0 - 30) ($deckY - 6) ($x1 - $x0 + 60) 26 13))
$g.FillRectangle((New-Object System.Drawing.SolidBrush $cream), $x0 - 18, $deckY - 120, 18, 140)
$g.FillRectangle((New-Object System.Drawing.SolidBrush $cream), $x1, $deckY - 120, 18, 140)
$g.Restore($artState)

# Title text, centred.
function Draw-Centered-Runs([object[]]$runs, [float]$y) {
    $fmt = [System.Drawing.StringFormat]::GenericTypographic.Clone()
    $fmt.FormatFlags = $fmt.FormatFlags -bor [System.Drawing.StringFormatFlags]::MeasureTrailingSpaces
    $total = 0.0
    foreach ($r in $runs) { $total += $g.MeasureString($r[0], $r[1], 10000, $fmt).Width }
    $x = ($W - $total) / 2
    foreach ($r in $runs) {
        $g.DrawString($r[0], $r[1], (New-Object System.Drawing.SolidBrush (C '#000000' 120)), $x + 5, $y + 6, $fmt)
        $g.DrawString($r[0], $r[1], (New-Object System.Drawing.SolidBrush $r[2]), $x, $y, $fmt)
        $x += $g.MeasureString($r[0], $r[1], 10000, $fmt).Width
    }
}
$titleFont = New-Object System.Drawing.Font 'Segoe UI Black', 92, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
$bridgeFont = New-Object System.Drawing.Font 'Bahnschrift', 150, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$subFont = New-Object System.Drawing.Font 'Bahnschrift', 40, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)

Draw-Centered-Runs @(@('SinglesSlinger', $titleFont, $gold), @('  +  ', $titleFont, $teal), @('Consignment', $titleFont, $coral)) 650
Draw-Centered-Runs @(, @('B R I D G E', $bridgeFont, $cream)) 770
Draw-Centered-Runs @(, @("Keeps your singles off consignment tables  $([char]0x00B7)  TCG Card Shop Simulator", $subFont, (C '#F4EBDD' 190))) 960

$g.Dispose()
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Wrote $out"
