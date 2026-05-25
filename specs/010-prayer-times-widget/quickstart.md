# Quickstart: Prayer Times Home Screen Widget

**Branch**: `010-prayer-times-widget` | **Date**: 2026-02-26

## Prerequisites

- Flutter SDK 3.10.4+
- Android Studio with API 24+ emulator or physical device
- Xcode 15+ with iOS 16+ simulator or physical device
- Prayer times must be enabled in app settings with a valid location

## Build & Run

### Android

```bash
# Build and install the app (widget is bundled with the app)
flutter run --debug
```

After install:
1. Long-press the home screen
2. Tap "Widgets"
3. Find "Hisn" in the widget list
4. Select either "Prayer Times (Small)" or "Prayer Times (Medium)"
5. Place it on the home screen

### iOS

```bash
# The WidgetKit extension is built automatically with the app
flutter run --debug
```

After install:
1. Long-press the home screen
2. Tap the "+" button (top-left)
3. Search for "Hisn" in the widget gallery
4. Select either small or medium size
5. Tap "Add Widget"

## Verification Checklist

### P1: Basic Widget Display (US1)

- [ ] Widget appears in the platform's widget picker under "Hisn"
- [ ] Both small (2x2) and medium (4x2) sizes are available
- [ ] All 5 prayer times are displayed with correct names
- [ ] Prayer times match the in-app prayer times exactly
- [ ] Next upcoming prayer is visually highlighted

### P1: Medium Widget Extras (FR-013, FR-014)

- [ ] Medium widget displays the current Hijri date
- [ ] Medium widget displays countdown to next prayer (e.g., "1h 23m")
- [ ] Countdown updates approximately every minute

### P2: Settings Changes (US2)

- [ ] Change calculation method in app → widget updates within 5 minutes
- [ ] Change location in app → widget shows new prayer times

### P2: Bilingual (US3)

- [ ] Set app to Arabic → widget shows Arabic prayer names (الفجر, الظهر, العصر, المغرب, العشاء) with RTL layout
- [ ] Set app to English → widget shows English names with LTR layout

### P2: Theme (FR-015)

- [ ] Enable dark mode on device → widget uses dark color scheme
- [ ] Enable light mode on device → widget uses light color scheme

### P3: Tap to Open (US4)

- [ ] Tap the widget → Hisn app opens to home screen

### Edge Cases

- [ ] Disable prayer feature in settings → widget shows setup prompt
- [ ] Fresh install, add widget before opening app → widget shows setup prompt
- [ ] After Isha passes → next prayer highlight wraps to Fajr or shows no highlight
- [ ] Widget works with airplane mode on (offline)

## Troubleshooting

**Widget not appearing in picker**: Ensure the app has been run at least once. On Android, the widget provider must be declared in `AndroidManifest.xml`. On iOS, the WidgetKit extension target must be included in the build scheme.

**Widget shows stale data**: Open the app to trigger a prayer time sync. On Android, the periodic alarm should refresh automatically. On iOS, WidgetKit may delay refreshes based on budget.

**Countdown not updating**: Android's `AlarmManager` may be affected by battery optimization. Ensure the app is not battery-restricted. On iOS, WidgetKit manages its own refresh budget — the countdown may lag by a few minutes when the device is inactive.
