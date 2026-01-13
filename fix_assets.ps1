
Add-Type -AssemblyName System.Drawing

function Create-Png($path, $color, $width, $height) {
    $bmp = New-Object System.Drawing.Bitmap $width, $height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromName($color))
    $g.FillRectangle($brush, 0, 0, $width, $height)
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose()
    $bmp.Dispose()
    Write-Host "Created $path"
}

$dirs = @(
    "mipmap-mdpi",
    "mipmap-hdpi",
    "mipmap-xhdpi",
    "mipmap-xxhdpi",
    "mipmap-xxxhdpi"
)

# Create simplified launcher icons (Green square)
foreach ($d in $dirs) {
    $path = "d:\hisn\android\app\src\main\res\$d\ic_launcher.png"
    Create-Png -path $path -color "SeaGreen" -width 144 -height 144
}

# Create simplified splash image (Dark Green square)
$splashPath = "d:\hisn\android\app\src\main\res\drawable\splash_image.png"
Create-Png -path $splashPath -color "DarkSlateGray" -width 1080 -height 1920
