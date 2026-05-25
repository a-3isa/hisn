# Tasks: Fix iOS Choose-Apps and Content Notification Behavior

**Input**: Design documents from `/specs/003-ios-apps-notification-fix/`
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, quickstart.md

**Organization**: Tasks grouped by user story for independent implementation and testing.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story (US1, US2)

## Path Conventions

- **Flutter**: `lib/` at repository root
- **iOS**: `ios/Runner/`, `ios/ShieldAction/`, `ios/DeviceActivityMonitor/` (if added)

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Ensure feature branch and iOS project are ready for changes

- [X] T001 Ensure on feature branch `003-ios-apps-notification-fix` and repo is clean
- [X] T002 [P] Add DeviceActivity extension target to Xcode project `ios/Runner.xcodeproj` for app-usage detection (research.md Decision 1)
- [X] T003 [P] Configure App Group capability (`group.com.ahmed.hisn`) for Runner and any new extension targets in `ios/Runner.xcodeproj`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Shared infrastructure that US1 and US2 depend on

**CRITICAL**: No user story work until this phase is complete

- [X] T004 Persist blocked app bundle IDs and next scheduled content (title, body, userInfo, intervalMinutes, lastDismissTime) to App Group UserDefaults in `lib/services/storage_service.dart` and `ios/Runner/ScreenTimeService.swift`
- [X] T005 Implement native method in `ios/Runner/AppDelegate.swift` to read from App Group and schedule content notification via `NotificationManager.scheduleContentNotification` when eligible (for use by US2 pre-scheduling; extension uses UNUserNotificationCenter directly in T008)
- [X] T006 Add Flutter-side sync: when `_scheduleContentNotificationIfEligible` runs or content is prefetched, write next scheduled content + interval + lastDismiss to App Group in `lib/main.dart` and `lib/services/storage_service.dart`

**Checkpoint**: App Group holds blocked apps and content; native can schedule content notification without Flutter

---

## Phase 3: User Story 1 - Choose Apps Selection Works on iOS (Priority: P1) – MVP

**Goal**: When user opens a blocked app, a content notification is sent. Blocked list persists and applies correctly.

**Independent Test**: Add apps to blocked list, open one—content notification appears. Remove app, open again—no notification. Persist across restarts.

### Implementation for User Story 1

- [X] T007 [US1] Create DeviceActivityMonitor extension in `ios/DeviceActivityMonitor/` that reads blocked bundle IDs from App Group and observes app-usage events for them (research.md Decision 1)
- [X] T008 [US1] In DeviceActivityMonitor, when blocked app usage is detected, read next scheduled content from App Group and schedule notification via `UNUserNotificationCenter` (extension runs in separate process; cannot use Runner's NotificationManager)
- [X] T009 [US1] Fix choose-apps persistence: ensure `ScreenTimeService.saveBlockedApps` and `loadBlockedApps` correctly map tokens to bundle IDs; validate in `ios/Runner/ScreenTimeManager.swift`
- [X] T010 [US1] Fix applyShields mapping: when Flutter calls `applyShields` with bundle IDs, ensure `ScreenTimeManager` matches tokens and applies shields; add logging for MAPPING FAILED in `ios/Runner/ScreenTimeManager.swift`
- [X] T011 [US1] Ensure blocked bundle IDs are written to App Group when user selects apps in `lib/screens/app_selection_screen.dart` and `lib/services/app_monitor_service.dart`

**Checkpoint**: US1 complete—opening a blocked app triggers content notification; selection persists

---

## Phase 4: User Story 2 - Content Notifications When Backgrounded or Closed (Priority: P2)

**Goal**: Content notifications are delivered when app is backgrounded or terminated, without user opening the app first.

**Independent Test**: Enable content notifications, background or force-close app, wait interval—notification appears. Repeat on TestFlight.

### Implementation for User Story 2

- [X] T012 [US2] In `ios/Runner/AppDelegate.swift`, on `application(_:didFinishLaunchingWithOptions:)`, call native pre-schedule logic: read interval + lastDismiss + next content from App Group; if eligible, schedule UNNotificationRequest via NotificationManager (research.md Decision 2)
- [X] T013 [US2] On `applicationDidBecomeActive`, have StorageService write latest content/interval to App Group in `lib/main.dart` so next cold start has current data
- [X] T014 [US2] Keep existing Flutter lifecycle scheduling in `lib/main.dart` `_scheduleContentNotificationIfEligible` on pause—acts as secondary path when app is backgrounded (not killed)
- [ ] T015 [US2] Verify TestFlight behavior: ensure no regression; document any system limitations (Low Power Mode, restricted background) in `specs/003-ios-apps-notification-fix/quickstart.md`

**Checkpoint**: US2 complete—content notifications fire when app is backgrounded or killed; TestFlight validated

---

## Phase 5: Polish & Cross-Cutting Concerns

**Purpose**: Validation and documentation

- [ ] T016 Run quickstart.md validation flows for US1 and US2 in `specs/003-ios-apps-notification-fix/quickstart.md`; verify iOS 15+ device compatibility (FR-005)
- [X] T017 [P] Add graceful handling when notification permission is denied or background execution is restricted (FR-004) in `ios/Runner/NotificationManager.swift` and `ios/Runner/AppDelegate.swift`
- [X] T018 [P] Update `specs/003-ios-apps-notification-fix/quickstart.md` with any TestFlight-specific notes or known limitations

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies—start immediately
- **Foundational (Phase 2)**: Depends on Setup—blocks all user stories
- **User Stories (Phase 3–4)**: Depend on Foundational; US1 and US2 can proceed in parallel after Phase 2
- **Polish (Phase 5)**: Depends on Phase 3 and 4

### User Story Dependencies

- **US1 (P1)**: Can start after Foundational—no US2 dependency
- **US2 (P2)**: Can start after Foundational—no US1 dependency; both use App Group and native scheduling

### Parallel Opportunities

- T002 and T003 can run in parallel
- T007–T011 (US1) and T012–T015 (US2) can be done in parallel by different developers after Phase 2
- T016, T017, T018 can overlap where applicable

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational
3. Complete Phase 3: US1
4. STOP and VALIDATE via quickstart US1 flow
5. Deploy/demo if ready

### Incremental Delivery

1. Setup + Foundational → foundation ready
2. Add US1 → validate independently → MVP
3. Add US2 → validate independently → full fix
4. Polish → quickstart validation, edge cases

---

## Summary

| Metric | Value |
|--------|-------|
| **Total tasks** | 18 |
| **US1 tasks** | 5 (T007–T011) |
| **US2 tasks** | 4 (T012–T015) |
| **Parallel opportunities** | T002/T003; US1/US2 after Phase 2; T016/T017/T018 |
| **MVP scope** | Phase 1 + 2 + 3 (US1) |

**Format validation**: All tasks use checklist format `- [ ] [ID] [P?] [Story?] Description with path`.
