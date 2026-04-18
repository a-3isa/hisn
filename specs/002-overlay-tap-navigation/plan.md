# Implementation Plan: Overlay and Notification Tap-to-Content Navigation

**Branch**: `002-overlay-tap-navigation` | **Date**: 2025-02-14 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/002-overlay-tap-navigation/spec.md`

## Summary

Fix and ensure navigation from overlay and notification taps: when the user taps on the content of the intervention overlay (content/text body only) or a content notification, the app must open and navigate to that content (Quran reader at chunk or Adhkar detail screen). Invalid content fallback: home screen. Platform-specific: Android overlay (native view + Flutter), Android content notification (HesnMonitorService), iOS content notification (NotificationManager).

## Technical Context

**Language/Version**: Dart 3.10.4 (Flutter), Kotlin 1.x (Android), Swift 5.x (iOS)  
**Primary Dependencies**: Flutter, Riverpod, get_it, injectable, shared_preferences, quran_library (existing from 001-core-flow)  
**Storage**: SharedPreferences (existing); no new storage  
**Testing**: flutter_test, manual overlay/notification tap flows  
**Target Platform**: iOS 15+, Android 21+  
**Project Type**: Mobile (Flutter + native Kotlin/Swift)  
**Performance Goals**: Navigation perceived as immediate; no crash on invalid content  
**Constraints**: Reuse OverlayNavigationHandler; maintain event-bus style native↔Flutter communication  
**Scale/Scope**: 2 surfaces (overlay, notification), 2 content types (Quran, Adhkar), 2 platforms (Android, iOS)

## Constitution Check

_GATE: Must pass before Phase 0 research. Re-check after Phase 1 design._

**Status**: Constitution at `.specify/memory/constitution.md` contains placeholders only; no ratified principles. Gates: N/A until constitution ratified.

## Project Structure

### Documentation (this feature)

```text
specs/002-overlay-tap-navigation/
├── plan.md              # This file
├── research.md          # Phase 0 output
├── data-model.md        # Phase 1 output (extends 001 entities)
├── quickstart.md        # Phase 1 output
├── contracts/           # Phase 1 output
└── tasks.md             # /speckit.tasks output (not created by /speckit.plan)
```

### Source Code (repository root)

```text
lib/
├── screens/
│   └── intervention_overlay_screen.dart   # Make content area tappable
└── services/
    └── overlay_navigation_handler.dart    # Reuse; add fallback to home

android/app/src/main/kotlin/com/ahmed/hisn/
├── OverlayService.kt          # Verify content tap target (content body only)
├── HesnMonitorService.kt      # Put content extras in notification openIntent
└── MainActivity.kt            # Pass content extras when handling notification tap

ios/Runner/
└── NotificationManager.swift  # Verify tap passes userInfo to Flutter
```

**Structure Decision**: Extends 001-core-flow. Changes are localized to overlay UI, notification Intent construction, and navigation handling. No new layers; reuse OverlayNavigationHandler and existing contracts.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| None | — | — |
