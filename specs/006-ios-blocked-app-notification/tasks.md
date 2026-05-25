# Tasks: iOS Blocked App Content Notifications

**Input**: Design documents from `/specs/006-ios-blocked-app-notification/`
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Organization**: Tasks are grouped by user story to enable independent implementation and testing.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: US1, US2, US3 (user stories from spec.md)
- Include exact file paths in descriptions

---

## Phase 1: Setup

**Purpose**: Prepare for iOS-specific changes

- [x] T001 Ensure DeviceActivityMonitor extension is embedded in Runner target in ios/Runner.xcodeproj/project.pbxproj (verify after shield removal)
- [x] T002 Verify Family Controls entitlement remains in ios/Runner/Runner.entitlements for DeviceActivity and ManagedSettings

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Remove shield overlay and enable notification-only mode. MUST complete before user stories.

- [x] T003 Remove ShieldConfiguration and ShieldAction targets, embed entries, and target dependencies from ios/Runner.xcodeproj/project.pbxproj
- [x] T004 In ios/Runner/ScreenTimeManager.swift applyShields: persist selection and write bundle IDs to App Group; do NOT set store.shield.applications (notification-only mode)
- [x] T005 In ios/Runner/ScreenTimeService.swift restoreShieldsOnLaunch: do NOT set store.shield.applications; only write blocked bundle IDs to App Group
- [x] T006 Verify DeviceActivity schedule is started when blocked apps exist (search for DeviceActivityCenter.startMonitoring); add if missing so eventDidReachThreshold fires

**Checkpoint**: No overlay on blocked app open; monitoring active. US1 and US3 base ready.

---

## Phase 3: User Story 1 - Content Notification on Blocked App Open (P1) MVP

**Goal**: When user opens a blocked app, a content notification (verse/dhikr) appears within 5 seconds instead of an overlay.

**Independent Test**: Add app to blocked list, enable content notifications, open blocked app → notification within 5 s. Content notifications off → no notification.

- [x] T007 [US1] In ios/DeviceActivityMonitor/DeviceActivityMonitorExtension.swift ensure scheduleContentNotificationFromAppGroup schedules notification with 1–5 s delay (current 1 s is OK)
- [x] T008 [US1] In ios/DeviceActivityMonitor/DeviceActivityMonitorExtension.swift ensure intervalMinutes ≤ 0 causes early return (no notification when content notifications off)
- [x] T009 [US1] Verify content (title, body, userInfo) is read from App Group and notification displays Quran/Adhkar per user preferences

**Checkpoint**: US1 complete—content notification on blocked app open within 5 s.

---

## Phase 4: User Story 2 - Content Notifications While Using Blocked App (P2)

**Goal**: When "show during usage" is on, send content notifications at the content interval (30/60/120 min) while user stays in blocked app. Timer resets when user leaves and returns.

**Independent Test**: Enable content notifications (30 min), enable "show during usage," open blocked app, stay for 30+ min → second notification. Leave and return → timer resets.

- [x] T010 [US2] Add show_during_usage key to AppGroupManager.writeContentNotification in ios/Runner/AppGroupManager.swift
- [x] T011 [US2] In ios/Runner/AppDelegate.swift writeContentNotificationToAppGroup handler: accept showDuringUsage from args and pass to AppGroupManager
- [x] T012 [US2] In lib/main.dart _writeContentNotificationToAppGroupOnResume: pass showOverlayDuringUsage (from settings) when invoking writeContentNotificationToAppGroup
- [x] T013 [US2] In ios/DeviceActivityMonitor/DeviceActivityMonitorExtension.swift: if show_during_usage and intervalMinutes > 0, schedule second notification with UNTimeIntervalNotificationTrigger for intervalMinutes, identifier hesn_blocked_app_during_usage
- [x] T014 [US2] In ios/Runner/AppDelegate.swift: on applicationDidBecomeActive (or didBecomeActiveNotification), cancel pending notification with identifier hesn_blocked_app_during_usage

**Checkpoint**: US2 complete—during-usage notifications with timer reset on return.

---

## Phase 5: User Story 3 - Overlay Removed on iOS (P3)

**Goal**: No shield overlay when opening a blocked app. User opens app normally; only content notification (if enabled).

**Independent Test**: Open blocked app on iOS → no overlay; app launches normally. Only content notification (if enabled).

- [ ] T015 [US3] Verify no overlay appears: build and run on device, add blocked app, open it—confirm no shield screen (manual)
- [x] T016 [US3] Remove or update syncAyahDataToAppGroup calls related to ShieldConfiguration (ios/Runner/ScreenTimeManager.swift applyShields) if they only served the shield overlay

**Checkpoint**: US3 complete—overlay fully removed.

---

## Phase 6: Polish & Cross-Cutting

**Purpose**: Cleanup and validation

- [x] T017 Update ios/scripts/strip_shield_extensions_for_app_store.rb to no-op or remove (Shield extensions no longer in project)
- [x] T018 Update ios/scripts/strip_shield_extensions_for_no_fc.rb to no-op or remove (Shield extensions no longer in project)
- [ ] T019 Run quickstart verification: open blocked app → notification within 5 s; during usage → second notification; leave/return → timer reset; no overlay (manual)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies
- **Phase 2 (Foundational)**: Depends on Phase 1; BLOCKS Phases 3–5
- **Phase 3 (US1)**: Depends on Phase 2
- **Phase 4 (US2)**: Depends on Phase 3 (extension must schedule immediate notification first)
- **Phase 5 (US3)**: Satisfied by Phase 2 (T003–T005); verification tasks only
- **Phase 6 (Polish)**: Depends on Phases 3–5

### User Story Dependencies

- **US1 (P1)**: After Foundational; no dependency on US2/US3
- **US2 (P2)**: After US1 (builds on DeviceActivityMonitor notification flow)
- **US3 (P3)**: Satisfied by Foundational phase; verification in Phase 5

### Parallel Opportunities

- T001, T002 [P] within Phase 1
- T003, T004, T005 [P] within Phase 2 (different files)
- T010, T011 [P] within Phase 4 (AppGroupManager vs AppDelegate)
- T017, T018 [P] within Phase 6

---

## Parallel Example: Phase 4 (US2)

```text
# Can run in parallel:
T010: AppGroupManager.writeContentNotification - add show_during_usage
T011: AppDelegate writeContentNotificationToAppGroup handler - accept showDuringUsage

# Sequential (T013 needs T010; T014 is independent):
T012: lib/main.dart - pass showOverlayDuringUsage
T013: DeviceActivityMonitorExtension - schedule during-usage notification
T014: AppDelegate - cancel on resume
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1: Setup
2. Phase 2: Foundational (remove shield, disable blocking)
3. Phase 3: US1 (content notification on open)
4. **STOP and VALIDATE**: Open blocked app → notification within 5 s, no overlay

### Incremental Delivery

1. Setup + Foundational → No overlay, monitoring active
2. US1 → Content notification on open (MVP)
3. US2 → During-usage notifications + timer reset
4. US3 → Verification (overlay removed)
5. Polish → Strip scripts, full validation

### Task Summary

| Phase | Tasks | Story |
|-------|-------|-------|
| Phase 1 Setup | T001–T002 | — |
| Phase 2 Foundational | T003–T006 | — |
| Phase 3 US1 | T007–T009 | US1 |
| Phase 4 US2 | T010–T014 | US2 |
| Phase 5 US3 | T015–T016 | US3 |
| Phase 6 Polish | T017–T019 | — |
| **Total** | **19 tasks** | |

**MVP scope**: Phases 1–3 (T001–T009) = 9 tasks.
