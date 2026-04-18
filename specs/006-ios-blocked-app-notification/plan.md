# Implementation Plan: iOS Blocked App Content Notifications

**Branch**: `006-ios-blocked-app-notification` | **Date**: 2026-02-16 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/006-ios-blocked-app-notification/spec.md`

## Summary

Replace the iOS shield overlay with content notifications when the user opens or uses a blocked app. Remove ShieldConfiguration and ShieldAction from the iOS build. Keep DeviceActivityMonitor to detect blocked-app usage and trigger content notifications within 5 seconds. Add "during usage" notifications at the content notification interval (30/60/120 min) when show during usage is enabled; timer resets when user leaves and returns. Use existing content notification infrastructure (App Group, Flutter content scheduler, MethodChannel).

## Technical Context

**Language/Version**: Dart 3.x (Flutter), Swift 5.x (iOS)
**Primary Dependencies**: Flutter, FamilyControls, ManagedSettings, DeviceActivity, UserNotifications
**Storage**: App Group UserDefaults (shared with DeviceActivityMonitor); SharedPreferences (Flutter)
**Testing**: Manual on device/simulator; DeviceActivityMonitor requires real device
**Target Platform**: iOS 15+
**Project Type**: Mobile (Flutter + native Swift)
**Performance Goals**: Content notification within 5 seconds of blocked app open
**Constraints**: DeviceActivityMonitor runs in separate process; extensions have limited execution time
**Scale/Scope**: iOS-only; Android unchanged

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

**Status**: Constitution at `.specify/memory/constitution.md` contains placeholders only. Gates: N/A.

## Project Structure

### Documentation (this feature)

```text
specs/006-ios-blocked-app-notification/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
└── tasks.md
```

### Source Code (repository root)

```text
ios/
├── Runner/                    # AppDelegate, ScreenTimeManager, AppGroupManager
├── DeviceActivityMonitor/     # DeviceActivityMonitorExtension.swift (keep, enhance)
├── ShieldConfiguration/       # REMOVE from project
├── ShieldAction/              # REMOVE from project
└── Runner.xcodeproj/

lib/                           # Flutter (minimal changes)
├── main.dart                  # Ensure App Group write includes showDuringUsage, interval
└── services/
```

**Structure Decision**: iOS-focused; Flutter side mainly ensures correct App Group payload. DeviceActivityMonitor remains; ShieldConfiguration and ShieldAction removed from Xcode project.

## Design Overview

### Phase 1: Remove Shield Extensions

- Remove ShieldConfiguration target and references from `ios/Runner.xcodeproj/project.pbxproj`
- Remove ShieldAction target and references from `ios/Runner.xcodeproj/project.pbxproj`
- Remove any ShieldConfiguration/ShieldAction embed entries and target dependencies
- Delete or archive `ios/ShieldConfiguration/` and `ios/ShieldAction/` directories (or keep for reference but exclude from build)

### Phase 2: App Group Payload for "During Usage"

- Extend `AppGroupManager.writeContentNotification` (or equivalent) to include:
  - `show_during_usage: Bool`
  - Content notification interval already written
- Flutter writes this when calling `writeContentNotificationToAppGroup` (from settings)
- DeviceActivityMonitor reads these and schedules follow-up notification for interval minutes when show during usage is on

### Phase 3: DeviceActivityMonitor Enhancements

- On `eventDidReachThreshold`: schedule immediate content notification (1–5 s) from App Group
- If `show_during_usage` and interval > 0: schedule a second notification for `intervalMinutes` later (using `UNTimeIntervalNotificationTrigger`)
- Use unique notification identifiers to avoid overwriting (e.g. `hesn_blocked_app_reminder`, `hesn_blocked_app_during_usage`)
- **Timer reset on leave/return**: DeviceActivityMonitor does not receive "user left app" callbacks. The main app receives `applicationDidBecomeActive` when user returns. Strategy: main app on resume reads App Group; if a "during usage" notification was scheduled for future, cancel it. Write `last_blocked_app_entry` to App Group from extension when event fires; main app on resume can infer "user left" and clear/cancel future during-usage notification. Next eventDidReachThreshold will schedule fresh pair. This approximates reset.

### Phase 4: ManagedSettings Shielding

- **Critical**: With ShieldConfiguration removed, `store.shield.applications` still blocks apps and shows a system default shield. Spec requires no overlay—user opens blocked app normally. Set `store.shield.applications = nil` (or empty) so apps are not blocked; user opens them freely. DeviceActivityMonitor and DeviceActivitySchedule track usage independently of blocking; monitoring continues to work. Apply this in `applyShields` when we want "notification only" mode: do not set `store.shield.applications`; instead, only persist the selection and write to App Group for DeviceActivityMonitor. The DeviceActivity schedule (if started separately) uses the same tokens for monitoring.

### Phase 5: Strip Scripts and Build Config

- Update or remove `strip_shield_extensions_for_app_store.rb` and `strip_shield_extensions_for_no_fc.rb`—extensions will no longer exist in project
- Ensure Runner still embeds DeviceActivityMonitor
- Ensure Family Controls entitlement remains for DeviceActivity and ManagedSettings (monitoring)

## Complexity Tracking

| Item | Why Needed | Alternative Rejected |
|------|------------|----------------------|
| Remove ShieldConfiguration + ShieldAction | Spec: overlay fully removed | Keeping disabled adds dead code and App Store risk |
| DeviceActivityMonitor kept | Only way to detect blocked-app usage in background | N/A |
| App Group for show_during_usage | Extension cannot call Flutter | N/A |
