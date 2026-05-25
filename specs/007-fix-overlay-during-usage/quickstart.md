# Quick Start: Fix Overlay During Blocked App Usage

**Feature**: 007-fix-overlay-during-usage  
**Date**: 2026-02-18

## Overview

Fix the Android overlay feature so overlays appear during continued blocked app usage when the setting is enabled. This is a bug fix focusing on session tracking and preference reading.

## Prerequisites

- Android development environment set up
- Flutter SDK 3.10.4+
- Kotlin 1.x
- Access to Android device/emulator for testing

## Key Files to Modify

1. **`android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt`**
   - Add logging around preference reading (line 461)
   - Add logging for session state transitions
   - Verify session tracking logic (lines 439-467)

2. **`lib/services/storage_service.dart`**
   - Verify preference syncing (lines 280-283)
   - Add logging to confirm writes

## Implementation Steps

### Step 1: Add Diagnostic Logging

Add comprehensive logging to understand current behavior:

```kotlin
// In HesnMonitorService.kt, around line 460-462
val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
val showDuringUsage = prefs.getBoolean(KEY_SHOW_OVERLAY_DURING_USAGE, true)
Log.d(TAG, "During usage check: showDuringUsage=$showDuringUsage, sameSession=$sameSession, overlayShownThisSession=$overlayShownThisSession, lastBlockedPackageName=$lastBlockedPackageName")
```

### Step 2: Verify Preference Sync

Check that preference is being written correctly from Flutter:

```dart
// In storage_service.dart, around line 280-283
await _nativePrefs!.setBool(
  'show_overlay_during_usage',  // Note: Flutter auto-adds "flutter." prefix
  settings.showOverlayDuringUsage,
);
if (kDebugMode) {
  ErrorHandler.logInfo('[StorageService] Synced show_overlay_during_usage=$showOverlayDuringUsage');
}
```

### Step 3: Test and Debug

1. Enable "Show overlay during usage" in settings
2. Open a blocked app
3. Dismiss the initial overlay
4. Continue using the app for longer than interruption interval
5. Check logs to see:
   - Is preference being read correctly?
   - Is `sameSession` true?
   - Is the "during usage" branch being entered?
   - Why is overlay not showing?

### Step 4: Fix Identified Issues

Based on log analysis, fix the root cause:
- If preference not read: Fix key or sync mechanism
- If session tracking wrong: Fix session state logic
- If timing issue: Adjust when `overlayShownThisSession` is reset

## Testing

### Manual Test Flow

1. **Enable Setting**:
   - Open app → Settings → Enable "Show overlay during usage"
   - Verify setting persists

2. **Test During Usage**:
   - Open blocked app (e.g., WhatsApp)
   - Dismiss initial overlay
   - Continue using app for 10+ minutes (if interval is 10 min)
   - Verify overlay reappears

3. **Test Setting Disabled**:
   - Disable "Show overlay during usage"
   - Open blocked app, dismiss overlay
   - Continue using - overlay should NOT reappear

4. **Test App Switching**:
   - Enable setting
   - Open blocked app A, dismiss overlay
   - Switch to blocked app B
   - Verify overlay appears immediately (new transition)
   - Continue using app B - verify overlay reappears

## Expected Behavior After Fix

- When setting enabled: Overlays appear at configured interval during continued usage
- When setting disabled: Overlays only appear on app open, not during usage
- Setting changes take effect immediately (within polling interval)
- Session tracking works correctly for app switches and backgrounding

## Debugging Tips

- Check logcat for "HesnMonitorService" logs
- Look for "During usage check" logs to see preference value
- Verify `sameSession` calculation is correct
- Check if `shouldShowOverlay()` is returning false when it shouldn't
- Verify preference key matches between Flutter and native

## Rollback Plan

If fix causes issues:
1. Revert changes to `HesnMonitorService.kt`
2. Revert changes to `storage_service.dart` (if any)
3. Feature will return to current behavior (overlay only on app open)
