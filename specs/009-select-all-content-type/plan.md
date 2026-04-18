# Implementation Plan: Select All and Content Type Integration

**Branch**: `009-select-all-content-type` | **Date**: 2026-02-26 | **Spec**: [spec.md](./spec.md)  
**Input**: Feature specification from `specs/009-select-all-content-type/spec.md`

## Summary

Two integrated changes: (1) Add a single toggle control "Select all" / "Deselect all" on the app selection screen, scoped to the current list (or filtered list when search is active), with persistence and full integration with overlay/native monitoring. (2) Ensure the content type setting (Quran only, Adhkar only, Both) is the single source of truth for all content selection and display paths—including fallback and mixed-content pools—with fallback to the other type when the selected type has no content available. No new backend or APIs; use existing Flutter storage, l10n, and content scheduler.

## Technical Context

**Language/Version**: Dart 3.10.4 (Flutter SDK ^3.10.4)  
**Primary Dependencies**: Flutter, flutter_riverpod, shared_preferences, device_apps, existing StorageService, ContentScheduler, AppMonitorService  
**Storage**: SharedPreferences (Flutter + native bridge); existing keys `hesn_blocked_apps`, `blocked_apps_list` (native), settings keys for content preferences  
**Testing**: Flutter test (test/); unit and widget tests for storage and scheduler  
**Target Platform**: Android, iOS (mobile app)  
**Project Type**: Mobile app (Flutter with Android/iOS native modules)  
**Performance Goals**: Select all/deselect all completes in &lt;500ms for typical device app list; content type read on every schedule/display path (already in use)  
**Constraints**: Offline-capable; no new network APIs; preserve backward compatibility for stored settings  
**Scale/Scope**: Single user per device; app list typically tens to low hundreds of apps; content types 2 (Quran, Adhkar)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Notes |
|-----------|--------|--------|
| I. Specification-First | Pass | spec.md, plan.md, tasks.md (to be created) aligned; requirements testable. |
| II. Reliability and Safety | Pass | No new background recovery flows; content fallback is in-process only. |
| III. Security and Operator Control | Pass | No privileged/replay APIs; local settings only. |
| IV. Observability | Pass | Existing logging; no new SLO claims. |
| V. Cross-Platform Consistency | Pass | Select all and content type are Flutter UI + shared storage; native reads same prefs. |
| Pre-implementation gate | Pass | tasks.md exists. |
| Contracts | Pass | Feature touches existing storage/scheduler; new contract documents keys and content-filter behavior. |

No violations. Complexity Tracking table left empty.

## Project Structure

### Documentation (this feature)

```text
specs/009-select-all-content-type/
├── plan.md              # This file
├── research.md           # Phase 0
├── data-model.md         # Phase 1
├── quickstart.md         # Phase 1
├── contracts/            # Phase 1 (content-type filter, select-all state)
├── checklists/
│   └── requirements.md
└── tasks.md              # Phase 2 (/speckit.tasks - not created by /speckit.plan)
```

### Source Code (repository root)

```text
lib/
├── screens/
│   ├── app_selection_screen.dart   # Select all / Deselect all UI + scope logic
│   └── settings_screen.dart        # Content type already present; ensure single source
├── services/
│   ├── storage_service.dart        # Persist blocked apps; already used
│   ├── content_scheduler.dart      # Filter by content type in all paths including fallback
│   └── app_monitor_service.dart   # Uses same blocked-app list (no change to contract)
├── models/
│   └── app_settings.dart           # contentPreferences already present
├── l10n/
│   ├── app_en.arb                  # New: selectAll, deselectAll (or equivalent)
│   └── app_ar.arb                  # New: same keys, Arabic
└── main.dart                       # Content type read for scheduling (already used)

android/   # Native reads blocked_apps_list; no change required if Flutter writes same format
ios/       # Same

test/
├── screens/
│   └── app_selection_screen_test.dart  # Select all scope, empty/loading, persistence
├── services/
│   ├── content_scheduler_test.dart     # Content type filter + fallback
│   └── storage_service_test.dart      # As needed
```

**Structure Decision**: Single Flutter project with `lib/`, `test/`, and platform folders. Changes are confined to `lib/screens/app_selection_screen.dart`, `lib/services/content_scheduler.dart`, l10n files, and any call sites that supply content to native/overlay. No new packages.

## Complexity Tracking

*(None; no constitution violations.)*
