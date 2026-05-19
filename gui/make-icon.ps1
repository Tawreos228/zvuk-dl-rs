# Генератор иконки для zvuk-dl GUI
# Apple-style: gradient blue squircle + white equalizer bars
# Запуск:  powershell -ExecutionPolicy Bypass -File make-icon.ps1

Add-Type -AssemblyName System.Drawing

$here    = Split-Path -Parent $MyInvocation.MyCommand.Path
$icoPath = Join-Path $here "zvuk-dl.ico"
$pngPath = Join-Path $here "zvuk-dl-icon.png"

function New-AppIcon([int]$size) {
    $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode      = "AntiAlias"
    $g.InterpolationMode  = "HighQualityBicubic"
    $g.PixelOffsetMode    = "HighQuality"
    $g.CompositingQuality = "HighQuality"
    $g.TextRenderingHint  = "AntiAliasGridFit"

    # ---- Squircle (rounded rect, ~22% radius) ----
    $r = [Math]::Max(1, [Math]::Round($size * 0.22))
    $rect = New-Object System.Drawing.Rectangle(0, 0, $size, $size)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddArc($rect.X,                   $rect.Y,                   $r*2, $r*2, 180, 90)
    $path.AddArc($rect.Right  - $r*2,       $rect.Y,                   $r*2, $r*2, 270, 90)
    $path.AddArc($rect.Right  - $r*2,       $rect.Bottom - $r*2,       $r*2, $r*2,   0, 90)
    $path.AddArc($rect.X,                   $rect.Bottom - $r*2,       $r*2, $r*2,  90, 90)
    $path.CloseFigure()

    # Vertical gradient (Apple-blue)
    $gradient = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        $rect,
        [System.Drawing.Color]::FromArgb(255, 90, 175, 255),   # top  #5AAFFF
        [System.Drawing.Color]::FromArgb(255,  0, 102, 214),   # bot  #0066D6
        [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
    $g.FillPath($gradient, $path)

    # ---- Top highlight (subtle glossy band) ----
    if ($size -ge 48) {
        $hlH = [int][Math]::Round($size * 0.5)
        $hlRect = New-Object System.Drawing.Rectangle(0, 0, [int]$size, $hlH)
        $hlBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
            $hlRect,
            [System.Drawing.Color]::FromArgb(38, 255, 255, 255),
            [System.Drawing.Color]::FromArgb( 0, 255, 255, 255),
            [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
        $g.SetClip($path)
        $g.FillRectangle($hlBrush, $hlRect)
        $g.ResetClip()
    }

    # ---- Equalizer bars (white, rounded) ----
    # 4 bars, heights as fraction of canvas, rhythmic
    $heights = @(0.34, 0.66, 0.46, 0.74)
    $barW    = [Math]::Max(2, [Math]::Round($size * 0.11))
    $gap     = [Math]::Max(1, [Math]::Round($size * 0.055))
    $totalW  = $barW * 4 + $gap * 3
    $startX  = [int][Math]::Round(($size - $totalW) / 2)
    $baseY   = [int][Math]::Round($size * 0.78)          # bottom baseline
    $barR    = [Math]::Max(1, [Math]::Round($barW * 0.45))
    $white   = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)

    for ($i = 0; $i -lt 4; $i++) {
        $h = [int][Math]::Round($size * $heights[$i])
        $x = $startX + $i * ($barW + $gap)
        $y = $baseY - $h
        if ($size -le 16) {
            # На 16px скругление портит читаемость — рисуем прямоугольником
            $g.FillRectangle($white, $x, $y, $barW, $h)
        } else {
            $bp = New-Object System.Drawing.Drawing2D.GraphicsPath
            $bp.AddArc($x,                $y,                  $barR*2, $barR*2, 180, 90)
            $bp.AddArc($x + $barW - $barR*2, $y,               $barR*2, $barR*2, 270, 90)
            $bp.AddArc($x + $barW - $barR*2, $baseY - $barR*2, $barR*2, $barR*2,   0, 90)
            $bp.AddArc($x,                $baseY - $barR*2,    $barR*2, $barR*2,  90, 90)
            $bp.CloseFigure()
            $g.FillPath($white, $bp)
        }
    }

    $g.Dispose()
    return $bmp
}

function Save-Png([string]$path, [int]$size) {
    $bmp = New-AppIcon $size
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

function Save-MultiSizeIco([string]$path, [int[]]$sizes) {
    # Готовим PNG для каждого размера
    $entries = New-Object System.Collections.ArrayList
    foreach ($sz in $sizes) {
        $bmp = New-AppIcon $sz
        $ms = New-Object System.IO.MemoryStream
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $bytes = $ms.ToArray()
        $ms.Dispose()
        $bmp.Dispose()
        [void]$entries.Add([pscustomobject]@{ Size = $sz; Bytes = $bytes })
    }

    # Считаем оффсеты
    $headerLen = 6 + 16 * $entries.Count
    $offset = $headerLen

    $fs = [System.IO.File]::Create($path)
    $bw = New-Object System.IO.BinaryWriter($fs)

    # ICONDIR
    $bw.Write([uint16]0)                # reserved
    $bw.Write([uint16]1)                # type = 1 (ICO)
    $bw.Write([uint16]$entries.Count)   # count

    # ICONDIRENTRY × N
    foreach ($e in $entries) {
        $w = if ($e.Size -ge 256) { 0 } else { $e.Size }
        $h = $w
        $bw.Write([byte]$w)             # width  (0 = 256)
        $bw.Write([byte]$h)             # height (0 = 256)
        $bw.Write([byte]0)              # color count
        $bw.Write([byte]0)              # reserved
        $bw.Write([uint16]1)            # color planes
        $bw.Write([uint16]32)           # bits per pixel
        $bw.Write([uint32]$e.Bytes.Length)
        $bw.Write([uint32]$offset)
        $offset += $e.Bytes.Length
    }

    # Image data (PNG bytes)
    foreach ($e in $entries) {
        $bw.Write($e.Bytes)
    }

    $bw.Close()
    $fs.Close()
}

Write-Host "Generating $icoPath ..."
Save-MultiSizeIco -path $icoPath -sizes @(16, 32, 48, 64, 128, 256)
$icoLen = (Get-Item $icoPath).Length
Write-Host "  -> $icoLen bytes"

Write-Host "Generating $pngPath (128px, для header в окне) ..."
Save-Png -path $pngPath -size 128
$pngLen = (Get-Item $pngPath).Length
Write-Host "  -> $pngLen bytes"

Write-Host "Done."
