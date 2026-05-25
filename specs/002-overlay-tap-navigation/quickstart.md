# Quickstart: Overlay and Notification Tap-to-Content Navigation

**Branch**: `002-overlay-tap-navigation` | **Date**: 2025-02-14

## Prerequisites

- Spec 001-core-flow implemented (Riverpod, SharedPreferences, OverlayNavigationHandler)
- Flutter SDK 3.10+, Android SDK 21+, Xcode 15+

## Setup

```bash
cd hisn
flutter pub get
flutter run        # Android
flutter run -d ios # iOS
```

## Validation Flows

### 1. Overlay Content Tap (Android)

1. Add a blocked app (e.g. Chrome) to the list
2. Open the blocked app; wait for overlay to appear
3. **Tap on the content** (Arabic text, reference, transliteration — not the buttons)
4. **Expected**: App opens, Quran reader or Adhkar detail screen shows at the tapped content
5. Repeat with Adhkar content when eligible (Fajr–Dhuhr, Asr–Maghrib for morning/evening adhkar)

### 2. Notification Tap (Android)

1. Ensure content notifications are enabled in settings
2. Background the app (or keep it closed) until a content notification appears
3. **Tap the notification**
4. **Expected**: App opens, Quran reader or Adhkar detail screen shows at the notification content

### 3. Notification Tap (iOS)

1. Background the app; wait for content notification
2. **Tap the notification**
3. **Expected**: App opens, Quran reader or Adhkar detail screen shows at the notification content

### 4. Invalid Content Fallback

1. Manually corrupt or remove scheduled content (dev/test only)
2. Trigger overlay or notification
3. Tap content/notification
4. **Expected**: App opens to home screen; no crash

## Key Paths

| Purpose | Path |
|---------|------|
| Spec | `specs/002-overlay-tap-navigation/spec.md` |
| Plan | `specs/002-overlay-tap-navigation/plan.md` |
| Flutter overlay content tap | `lib/screens/intervention_overlay_screen.dart` |
| Navigation handler | `lib/services/overlay_navigation_handler.dart` |
| Android overlay tap | `android/.../OverlayService.kt` |
| Android notification Intent | `android/.../HesnMonitorService.kt` |
| iOS notification tap | `ios/Runner/NotificationManager.swift` |
| MainActivity tap handling | `android/.../MainActivity.kt` |
