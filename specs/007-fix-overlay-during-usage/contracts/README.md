# Contracts: Fix Overlay During Blocked App Usage

**Feature**: 007-fix-overlay-during-usage  
**Date**: 2026-02-18

## API Contracts

**No API contracts required** - This is a bug fix within existing architecture. No new endpoints, method channels, or interfaces are being added.

## Existing Contracts Used

- **SharedPreferences Contract**: Flutter ↔ Native Android preference syncing
  - Flutter writes via `SharedPreferences.setBool()`
  - Native reads via `SharedPreferences.getBoolean()`
  - Key: `"flutter.show_overlay_during_usage"` (Flutter auto-adds "flutter." prefix)

- **MethodChannel Contract**: Existing Flutter ↔ Native communication
  - No changes required

- **BroadcastReceiver Contract**: OverlayService ↔ HesnMonitorService
  - `ACTION_OVERLAY_DISMISSED`: Overlay dismissed by user
  - `ACTION_OVERLAY_SHOWN`: Overlay content displayed
  - No changes required

## Internal Contracts

- **Session Tracking State**:
  - `overlayShownThisSession`: Boolean flag for current session
  - `lastBlockedPackageName`: String? for package name tracking
  - Persisted via `"last_session_package"` key

- **Preference Sync Contract**:
  - Flutter: `AppSettings.showOverlayDuringUsage` → `StorageService.saveSettings()`
  - Native: `SharedPreferences.getBoolean(KEY_SHOW_OVERLAY_DURING_USAGE, true)`
  - Must maintain consistency between Flutter and native
