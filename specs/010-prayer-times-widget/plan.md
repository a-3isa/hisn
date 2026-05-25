# Implementation Plan: Prayer Times Home Screen Widget

**Branch**: `010-prayer-times-widget` | **Date**: 2026-02-26 | **Spec**: [spec.md](spec.md)
**Input**: Feature specification from `/specs/010-prayer-times-widget/spec.md`

## Summary

Add native home screen widgets (Android AppWidget + iOS WidgetKit) that display today's five daily prayer times with next-prayer highlighting, Hijri date, and countdown timer. Two size variants: small (2x2, times only) and medium (4x2, times + Hijri date + countdown). Widget reads pre-calculated prayer times from SharedPreferences (Android) / UserDefaults via App Group (iOS), adapts to system light/dark mode, and supports Arabic/English.

## Technical Context

**Language/Version**: Dart 3.10.4 (Flutter), Kotlin (Android native widget), Swift (iOS WidgetKit extension)
**Primary Dependencies**: `adhan` ^2.0.0+1 (prayer calc), `hijri` ^3.0.0 (Hijri date — Flutter only), Android AppWidget API, iOS WidgetKit
**Storage**: SharedPreferences (`FlutterSharedPreferences`) on Android, UserDefaults (standard + App Group `group.com.ahmed.hisn`) on iOS
**Testing**: Manual widget testing on both platforms; Flutter unit tests for data sync logic
**Target Platform**: Android 7+ (API 24+), iOS 16+
**Project Type**: Mobile app — Flutter + native platform modules
**Performance Goals**: Widget renders in <500ms; countdown updates every 60 seconds
**Constraints**: Offline-capable; no network required; battery-efficient (no wake locks)
**Scale/Scope**: 5 prayer times per day; 2 widget sizes; 2 languages; 2 platforms

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Gate | Requirement | Status | Notes |
|------|------------|--------|-------|
| I. Spec-First | spec.md → plan.md → tasks.md traceable | PASS | spec.md complete with clarifications |
| II. Reliability | Background recovery defined | PASS | Widget update uses platform-standard scheduling (AlarmManager / WidgetKit Timeline); no custom background service |
| III. Security | No privileged actions | PASS | Widget is read-only; no auth, no server calls |
| IV. Observability | Signals mapped to success criteria | PASS | SC-002 (accuracy) verified via manual test; SC-003 (update delay) verified via timestamp comparison |
| V. Cross-Platform | Android + iOS scope documented | PASS | Both platforms in spec FR-010; platform-specific deviations documented in research.md |

No violations. No complexity tracking needed.

## Project Structure

### Documentation (this feature)

```text
specs/010-prayer-times-widget/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── widget-data-bridge.yaml
└── tasks.md
```

### Source Code (repository root)

```text
android/app/src/main/
├── kotlin/com/ahmed/hisn/
│   ├── PrayerTimesWidgetProvider.kt      # AppWidget provider (small + medium)
│   └── PrayerTimesWidgetUtils.kt         # Shared helper: read prefs, format, Hijri
├── res/
│   ├── layout/widget_prayer_times_small.xml
│   ├── layout/widget_prayer_times_medium.xml
│   ├── xml/prayer_times_widget_small_info.xml
│   └── xml/prayer_times_widget_medium_info.xml

ios/
├── PrayerTimesWidget/                    # WidgetKit extension target
│   ├── PrayerTimesWidget.swift           # Widget entry point + timeline provider
│   ├── PrayerTimesSmallView.swift        # Small widget SwiftUI view
│   ├── PrayerTimesMediumView.swift       # Medium widget SwiftUI view
│   ├── PrayerTimesWidgetBundle.swift      # Widget bundle declaration
│   └── Info.plist

lib/services/
├── prayer_service.dart                   # Existing — extended to sync widget data
└── storage_service.dart                  # Existing — extended to write widget keys
```

**Structure Decision**: Native platform widget extensions in their standard locations. Android uses AppWidget XML + Kotlin provider; iOS uses a new WidgetKit extension target. Flutter layer extended to sync additional widget data (Hijri date, language) to native storage. No new Flutter packages required.
