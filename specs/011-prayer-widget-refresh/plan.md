# Implementation Plan: Prayer Widget Refresh Button

**Branch**: `011-prayer-widget-refresh` | **Date**: 2026-03-04 | **Spec**: [spec.md](./spec.md)  
**Input**: Feature specification from `/specs/011-prayer-widget-refresh/spec.md`

## Summary

Add a refresh icon in the prayer widget header on the home screen. On tap, the app fetches device current location (when available), updates stored prayer location, recalculates prayer times, and updates the widget; on failure, shows a localized toast/snackbar. Refresh is debounced (single in-flight). Technical approach: reuse `PrayerServiceHelper.getCurrentLocation()` or `LocationService().determinePosition()`, persist via `StorageService.savePrayerSettings`, recalculate via `PrayerService.getTodayPrayerTimes()` and existing sync/scheduler; add `isRefreshing` guard and SnackBar for errors; new l10n keys for messages.

## Technical Context

**Language/Version**: Dart 3.10.4 (Flutter), Kotlin (Android)  
**Primary Dependencies**: Flutter (Material), adhan, geolocator (LocationService), method channel `com.ahmed.app/prayer` (PrayerServiceHelper)  
**Storage**: SharedPreferences (Flutter) / StorageService (prayer settings); no new storage  
**Testing**: Flutter widget tests / manual verification per quickstart.md  
**Target Platform**: Android, iOS (in-app widget on home screen)  
**Project Type**: Mobile app (Flutter + native modules)  
**Performance Goals**: Refresh completes within 5 seconds under normal conditions (SC-001)  
**Constraints**: Single refresh in flight; no blocking UI; localized messages (ar/en)  
**Scale/Scope**: Single widget on home screen; reuses existing prayer and location services  

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Notes |
|----------|--------|-------|
| **I. Specification-First** | Pass | spec.md, plan.md, tasks (to be created) traceable; requirements testable. |
| **II. Reliability / Background** | N/A | Refresh is user-triggered (tap); no background revive flow. |
| **III. Security / Operator** | N/A | No privileged or replay operations. |
| **IV. Observability** | Optional | Log refresh start/success/failure for debugging; no SLO mandate. |
| **V. Cross-Platform** | Pass | In-app widget is Flutter; location/refresh logic in Dart; native method channel already used for prayer. |
| **Pre-implementation gate** | Pending | tasks.md to be created by `/speckit.tasks`. |
| **Contracts** | Pass | contracts/refresh-action-flow.yaml added; no change to existing widget-data-bridge. |

## Project Structure

### Documentation (this feature)

```text
specs/[###-feature]/
├── plan.md              # This file (/speckit.plan command output)
├── research.md          # Phase 0 output (/speckit.plan command)
├── data-model.md        # Phase 1 output (/speckit.plan command)
├── quickstart.md        # Phase 1 output (/speckit.plan command)
├── contracts/           # Phase 1 output (/speckit.plan command)
└── tasks.md             # Phase 2 output (/speckit.tasks command - NOT created by /speckit.plan)
```

### Source Code (repository root)

```text
lib/
├── screens/
│   └── home_screen.dart          # Hosts PrayerTimesWidget
├── widgets/
│   └── prayer_times_widget.dart  # Add refresh icon + handler, isRefreshing state
├── services/
│   ├── prayer_service.dart       # getTodayPrayerTimes (unchanged)
│   ├── prayer_service_helper.dart # getCurrentLocation, updatePrayerSettings
│   ├── storage_service.dart     # savePrayerSettings, loadPrayerSettings
│   └── location_service.dart    # determinePosition (Dart fallback)
├── l10n/
│   ├── app_en.arb               # New keys: refresh failure messages
│   └── app_ar.arb               # New keys: refresh failure messages (Arabic)
└── ...

android/
└── app/src/main/kotlin/...      # No change for this feature (method channel already exists)

ios/
└── ...                          # No change for this feature (method channel already exists)
```

**Structure Decision**: Flutter-first; changes are in `lib/widgets/prayer_times_widget.dart` (UI + refresh flow), optional use of `lib/services/prayer_service_helper.dart` and `lib/services/location_service.dart`, and new l10n keys. Native layers unchanged.

## Complexity Tracking

No constitution violations. This section left empty.
