# Quickstart: Prayer Widget Refresh

**Branch**: 011-prayer-widget-refresh  
**Date**: 2026-03-04

## Prerequisites

- App built and runnable (Flutter).
- Prayer times enabled in settings with a valid stored location (so the prayer widget is visible on home).

## Verification steps

### 1. Happy path — refresh with current location

1. Open the app and go to the home screen.
2. Ensure the prayer widget is visible (prayer tracking enabled, location set).
3. Tap the **refresh icon** in the prayer widget header (next to the title).
4. **Expected**: Icon shows a brief loading state; widget then shows recalculated prayer times (using current device location if available; stored location updated when current location was used).
5. **Success criteria**: Updated times appear within 5 seconds; no crash; icon returns to normal.

### 2. Fallback — refresh when current location unavailable

1. Disable location permission for the app (or use a device/simulator with location off).
2. Ensure prayer settings already have a stored location (e.g. set previously in settings).
3. On home screen, tap the refresh icon.
4. **Expected**: App uses stored location; widget shows times without updating location; no SnackBar error (fallback succeeded).
5. **Success criteria**: Widget shows times; no crash.

### 3. Failure — no location and no stored location

1. Disable location permission; clear app data or use a fresh install so there is no stored prayer location.
2. Enable prayer tracking (if possible without location) or use a state where the widget is still shown but location is missing.
3. Tap the refresh icon.
4. **Expected**: SnackBar appears with a localized message (e.g. location unavailable or update in settings); widget remains in a consistent state; icon returns to normal.
5. **Success criteria**: User sees clear feedback; app does not crash or hang.

### 4. Debounce — rapid taps

1. On home screen, tap the refresh icon several times quickly.
2. **Expected**: Only one refresh runs; icon shows loading until that refresh completes; no duplicate network/calls.
3. **Success criteria**: Single refresh; no errors from concurrent refresh.

### 5. Localization

1. Switch app language to Arabic.
2. Trigger a refresh failure (e.g. no location, no stored location) and check SnackBar text.
3. **Expected**: Message is in Arabic (using app l10n).
4. **Success criteria**: All user-visible refresh messages respect app locale.

## Run (development)

```bash
cd D:\hisn
flutter run
```

Navigate to home; use steps above. For Android device/simulator with location, use system settings or developer options to toggle location on/off as needed.
