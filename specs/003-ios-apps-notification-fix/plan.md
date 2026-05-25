# Implementation Plan: Fix iOS Choose-Apps and Content Notification Behavior

**Branch**: `003-ios-apps-notification-fix` | **Date**: 2025-02-16 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/003-ios-apps-notification-fix/spec.md`

## Summary

Fix two iOS issues: (1) Choose-apps logic—when user opens a blocked app, a content notification must be sent; blocked app selection must persist and be correctly applied. (2) Content notifications must be delivered when the app is backgrounded or terminated, not only when the app is opened (TestFlight regression). Root causes: iOS has no equivalent of Android's foreground-app monitoring; content notifications are scheduled only in Flutter lifecycle (paused), so if the app is killed before pause or TestFlight restricts background execution, scheduling never occurs.

## Technical Context

**Language/Version**: Dart 3.10.4 (Flutter), Swift 5.x (iOS)  
**Primary Dependencies**: Flutter, FamilyControls, ManagedSettings, UserNotifications, DeviceActivity (if used for app-usage detection)  
**Storage**: SharedPreferences / UserDefaults, App Group for extension communication  
**Testing**: Manual on device and TestFlight; Xcode simulators limited for FamilyControls  
**Target Platform**: iOS 15+ (FamilyControls requires iOS 15+; DeviceActivityMonitor iOS 15+)  
**Project Type**: Mobile (Flutter + native Swift)  
**Performance Goals**: Content notification delivered within configured interval when app is backgrounded/terminated  
**Constraints**: iOS does not allow foreground-app detection like Android UsageStats; must use DeviceActivityMonitor or alternative; TestFlight may restrict background execution  
**Scale/Scope**: 2 fixes (choose-apps trigger, content notification delivery), iOS only

## Constitution Check

_GATE: Must pass before Phase 0 research. Re-check after Phase 1 design._

**Status**: Constitution at `.specify/memory/constitution.md` contains placeholders only; no ratified principles. Gates: N/A until constitution ratified.

## Project Structure

### Documentation (this feature)

```text
specs/003-ios-apps-notification-fix/
├── plan.md              # This file
├── research.md          # Phase 0 output
├── data-model.md        # Phase 1 output
├── quickstart.md        # Phase 1 output
├── contracts/           # Phase 1 output (if needed)
└── tasks.md             # /speckit.tasks output
```

### Source Code (repository root)

```text
lib/
├── main.dart                    # Content notification scheduling trigger
└── services/
    └── storage_service.dart     # Blocked apps persistence (shared with native)

ios/
├── Runner/
│   ├── AppDelegate.swift        # Method channel, content notification scheduling
│   ├── NotificationManager.swift # UNUserNotificationCenter scheduling
│   ├── ScreenTimeManager.swift  # FamilyControls, applyShields, app picker
│   └── ScreenTimeService.swift  # Blocked apps tokens persistence
├── ShieldAction/                # ShieldActionExtension
└── [DeviceActivityMonitor target if added]  # Optional: detect app usage for trigger
```

**Structure Decision**: Extends 001-core-flow and 002-overlay-tap-navigation. Changes are iOS-specific: ScreenTimeManager/ScreenTimeService for choose-apps; NotificationManager/AppDelegate for content notification scheduling; possibly new DeviceActivityMonitor extension for "open blocked app" detection.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| DeviceActivityMonitor (if used) | Detect when user opens a blocked app on iOS | No simpler iOS API for app-usage detection; FamilyControls shields don't provide "app opened" callback before shield shows |
| Background scheduling strategy | Content notifications when app killed | Flutter lifecycle (paused) unreliable when app killed; need native pre-scheduling or BGTaskScheduler |
