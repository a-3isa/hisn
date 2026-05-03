$filePath = 'd:\hisn\android\app\src\main\kotlin\com\ahmed\hisn\HesnMonitorService.kt'
$content = Get-Content $filePath -Raw
$content = $content.Replace('.putLong(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, explicitLastDisplayed.toLong())', '.putInt(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, explicitLastDisplayed)')
$content = $content.Replace('.putLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, explicitPrefetch.toLong())', '.putInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, explicitPrefetch)')
Set-Content $filePath -Value $content -NoNewline
Write-Host "Done - replaced putLong with putInt in HesnMonitorService.kt"
