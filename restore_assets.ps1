
Add-Type -AssemblyName System.Drawing

function Resize-Image($srcPath, $destPath, $width, $height) {
    try {
        $srcImage = [System.Drawing.Image]::FromFile($srcPath)
        $bmp = New-Object System.Drawing.Bitmap $width, $height
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
        
        $g.DrawImage($srcImage, 0, 0, $width, $height)
        
        $bmp.Save($destPath, [System.Drawing.Imaging.ImageFormat]::Png)
        
        $g.Dispose()
        $bmp.Dispose()
        $srcImage.Dispose()
        Write-Host "Processed $destPath"
    } catch {
        Write-Error "Failed to process $srcPath to $destPath : $_"
    }
}

$iconSource = "C:\Users\user\.gemini\antigravity\brain\ec80c317-7258-4539-bd47-204b7ffe09c1\app_icon_1768161296969.png"
$splashSource = "C:\Users\user\.gemini\antigravity\brain\ec80c317-7258-4539-bd47-204b7ffe09c1\splash_image_1768161309426.png"

# Icon densities
$iconSizes = @{
    "mipmap-mdpi" = 48
    "mipmap-hdpi" = 72
    "mipmap-xhdpi" = 96
    "mipmap-xxhdpi" = 144
    "mipmap-xxxhdpi" = 192
}

foreach ($key in $iconSizes.Keys) {
    $dest = "d:\hisn\android\app\src\main\res\$key\ic_launcher.png"
    Resize-Image -srcPath $iconSource -destPath $dest -width $iconSizes[$key] -height $iconSizes[$key]
}

# Splash image (single density for now, usually drawable-xxhdpi or similar, putting in drawable matches current setup)
$splashDest = "d:\hisn\android\app\src\main\res\drawable\splash_image.png"
# Resize splash to reasonable max texture size (e.g. 1080p width)
Resize-Image -srcPath $splashSource -destPath $splashDest -width 1080 -height 1920
