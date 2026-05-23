param(
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]] $Artifacts
)

$ErrorActionPreference = "Stop"

if (-not $Artifacts -or $Artifacts.Count -eq 0) {
  $Artifacts = @(
    "build/app/outputs/flutter-apk/app-arm64-v8a-release.apk",
    "build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk",
    "build/app/outputs/flutter-apk/app-x86_64-release.apk",
    "build/app/outputs/bundle/release/app-release.aab"
  )
}

Add-Type -AssemblyName System.IO.Compression.FileSystem

function Test-Entry {
  param(
    [System.IO.Compression.ZipArchive] $Archive,
    [string] $Pattern
  )

  foreach ($entry in $Archive.Entries) {
    if ($entry.FullName -like $Pattern) {
      return $true
    }
  }
  return $false
}

$failed = $false

foreach ($artifact in $Artifacts) {
  if (-not (Test-Path -LiteralPath $artifact)) {
    Write-Warning "Skipping missing artifact: $artifact"
    continue
  }

  $resolvedArtifact = [string](Resolve-Path -LiteralPath $artifact)
  $archive = [System.IO.Compression.ZipFile]::OpenRead($resolvedArtifact)
  try {
    $isBundle = [IO.Path]::GetExtension($artifact).ToLowerInvariant() -eq ".aab"
    $libPrefix = if ($isBundle) { "base/lib/*" } else { "lib/*" }
    $assetPath = if ($isBundle) {
      "base/assets/flutter_assets/assets/content/quran_content_index.json"
    } else {
      "assets/flutter_assets/assets/content/quran_content_index.json"
    }

    $checks = @(
      @{ Name = "libflutter.so"; Pattern = "$libPrefix/libflutter.so" },
      @{ Name = "libapp.so"; Pattern = "$libPrefix/libapp.so" },
      @{ Name = "quran_content_index.json"; Pattern = $assetPath }
    )

    $artifactFailed = $false
    foreach ($check in $checks) {
      if (-not (Test-Entry -Archive $archive -Pattern $check.Pattern)) {
        Write-Host "ERROR: $artifact is missing $($check.Name) ($($check.Pattern))" -ForegroundColor Red
        $failed = $true
        $artifactFailed = $true
      }
    }

    if (-not $artifactFailed) {
      Write-Host "OK: $artifact"
    }
  } finally {
    $archive.Dispose()
  }
}

if ($failed) {
  exit 1
}
