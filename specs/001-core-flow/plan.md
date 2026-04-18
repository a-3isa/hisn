# Implementation Plan: Core Flows

**Branch**: `001-core-flow` | **Date**: 2025-02-14 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/001-core-flow/spec.md`

**Note**: This template is filled in by the `/speckit.plan` command. See `.specify/templates/commands/plan.md` for the execution workflow.

## Summary

Unified Quran progress and feature integration across home screen, intervention overlays, content notifications, and Quran reader. Progress is chunk-based with a single source of truth. **Architecture refactor**: Riverpod (state), get_it+injectable (DI), SharedPreferences (single persistence), phased migration with feature flags, layer-first structure, Dart-only logic (native for platform APIs).

## Technical Context

**Event Bus**: Services communicate via MethodChannel / callbacks / streams—no shared mutable state. There is no separate event-bus library; "event bus" means publish–subscribe style communication without shared in-memory state.
**Language/Version**: Dart 3.10.4 (Flutter), Kotlin 1.x (Android), Swift 5.x (iOS)  
**State Management**: Riverpod 3.x (replacing GetX)  
**Dependency Injection**: get_it + injectable (code generation)  
**Storage**: SharedPreferences only (single persistence; Hive removed; sqflite retained for Quran content in quran_library)  
**Flutter ↔ Native**: SharedPreferences (same prefs file; both Flutter and native read/write)  
**Migration**: Phased rollout with feature flags  
**Code Organization**: Layer-first (lib/services/, lib/screens/, lib/models/, lib/widgets/)  
**Logic Split**: Dart-only business logic; native handles platform APIs only (overlay, notifications, app monitoring)  
**Primary Dependencies**: Flutter, Riverpod, get_it, injectable, shared_preferences, sqflite, quran_library, device_apps, Firebase Messaging  
**Testing**: flutter_test, integration tests for overlay, service restart, content scheduler  
**Target Platform**: iOS 15+, Android 21+  
**Project Type**: Mobile (Flutter + native Kotlin/Swift)  
**Performance Goals**: Progress updates <100ms, instant overlay, 60fps  
**Constraints**: Offline-capable, single storage, Dart-native logic separation  
**Scale/Scope**: 8 flows, 6236 verses, ~50 screens

## Constitution Check

_GATE: Must pass before Phase 0 research. Re-check after Phase 1 design._

**Status**: Constitution at `.specify/memory/constitution.md` contains placeholders only; no ratified principles. Gates: N/A until constitution ratified.

## Project Structure

### Documentation (this feature)

```text
specs/001-core-flow/
├── plan.md              # This file
├── research.md          # Phase 0 output (architecture decisions)
├── data-model.md        # Phase 1 output
├── quickstart.md        # Phase 1 output
├── contracts/           # Phase 1 output
└── tasks.md             # /speckit.tasks output
```

### Source Code (repository root)

```text
lib/
├── models/           # content_item, app_settings, quran_verse
├── services/         # storage_service, content_scheduler, database_service,
│                     # app_monitor_service, prayer_service, overlay_navigation_handler
├── screens/          # home_screen, settings_screen, intervention_overlay_screen,
│                     # onboarding_screen (quran via quran_library)
├── widgets/
├── providers/        # Riverpod providers (new)
└── injection.dart    # get_it + injectable config (new)

packages/
├── quran_library/    # Quran reader, surah list, bookmarks (sqflite for content)
└── device_apps/      # Android app detection

android/app/src/main/kotlin/com/ahmed/hisn/
├── ContentManager.kt
├── OverlayService.kt
├── HesnMonitorService.kt
├── BootWorker.kt
├── PrayerSchedulerService.kt
└── NotificationHelper.kt

ios/Runner/
├── ScreenTimeManager.swift
├── NotificationManager.swift
└── AppDelegate.swift

test/
├── integration/
└── services/
```

**Structure Decision**: Layer-first. SharedPreferences for app state (both Flutter and native). sqflite in quran_library for Quran content only. Native Kotlin/Swift for overlay, notifications, app monitoring; all business logic in Dart.

## Complexity Tracking

| Violation         | Why Needed                                      | Simpler Alternative Rejected Because                              |
| ----------------- | ----------------------------------------------- | ----------------------------------------------------------------- |
| Riverpod + get_it | Riverpod for reactive UI; get_it for service DI | Provider/ChangeNotifier: less testability; GetX: maintenance risk |
