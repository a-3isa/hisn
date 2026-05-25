# Tasks: Fix Overlay During Blocked App Usage

**Input**: Design documents from `/specs/007-fix-overlay-during-usage/`
**Prerequisites**: plan.md ✅, spec.md ✅, research.md ✅, data-model.md ✅, contracts/ ✅

**Tests**: Tests are OPTIONAL for this bug fix. Focus on diagnostic logging and manual testing.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2)
- Include exact file paths in descriptions

## Phase 1: Diagnostic Logging (Understanding the Issue)

**Purpose**: Add comprehensive logging to diagnose why overlay during usage is not working

**⚠️ CRITICAL**: This phase must complete before attempting fixes to understand the root cause

- [X] T001 [P] Add logging for preference reading in `android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt` around line 461 to log when preference is read and its value
- [X] T002 [P] Add logging for session state calculation in `android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt` around line 440 to log `sameSession`, `overlayShownThisSession`, and `lastBlockedPackageName` values
- [X] T003 [P] Add logging for "during usage" branch entry in `android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt` around line 459 to log when branch is entered vs skipped
- [X] T004 [P] Add logging for preference sync in `lib/services/storage_service.dart` around line 280-283 to confirm preference is written when setting changes
- [X] T005 Add logging for overlay dismiss event in `android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt` around line 71 to verify `overlayShownThisSession` is set correctly

**Checkpoint**: Diagnostic logging complete - ready to test and analyze logs

---

## Phase 2: User Story 1 - Overlay Appears During Continuous Blocked App Usage (Priority: P1) 🎯 MVP

**Goal**: Fix the overlay feature so overlays appear during continued blocked app usage when setting is enabled

**Independent Test**: Enable the setting, open a blocked app, dismiss the initial overlay, continue using the app for longer than the interruption interval, and verify that the overlay reappears.

### Implementation for User Story 1

- [X] T006 [US1] Review session tracking logic in `android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt` lines 439-467 to identify any bugs in `sameSession` calculation or `overlayShownThisSession` state management
- [X] T007 [US1] Fix preference reading in `android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt` line 461 if preference key mismatch is identified from diagnostic logs
- [X] T008 [US1] Fix session tracking logic in `android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt` lines 439-467 if session state management issues are identified from diagnostic logs
- [X] T009 [US1] Verify preference key consistency between Flutter and native in `lib/services/storage_service.dart` line 281 and `android/app/src/main/kotlin/com/ahmed/hisn/Constants.kt` line 29
- [ ] T010 [US1] Test overlay during usage flow: enable setting, open blocked app, dismiss overlay, wait for interval, verify overlay reappears

**Checkpoint**: At this point, User Story 1 should be fully functional - overlays appear during continued usage when setting is enabled

---

## Phase 3: User Story 2 - Setting Preference Persists and Syncs Correctly (Priority: P2)

**Goal**: Verify and fix preference syncing between Flutter settings and native Android service

**Independent Test**: Toggle the setting on/off in the settings screen, then verify that the native service reads the correct value.

### Implementation for User Story 2

- [ ] T011 [US2] Verify preference sync mechanism in `lib/services/storage_service.dart` lines 280-283 to ensure `show_overlay_during_usage` is synced correctly to native SharedPreferences
- [ ] T012 [US2] Test preference sync: toggle setting in Flutter UI, verify native reads correct value within polling interval (500ms)
- [ ] T013 [US2] Test preference change during active session: change setting while blocked app is open, verify new value is respected in next overlay check
- [ ] T014 [US2] Verify preference persistence: restart app, verify setting persists and native reads correct value

**Checkpoint**: At this point, User Stories 1 AND 2 should both work independently - preference syncs correctly and overlays appear during usage

---

## Phase 4: Edge Cases & Polish

**Purpose**: Handle edge cases and ensure robust behavior

- [ ] T015 [P] Test app switching: enable setting, open blocked app A, dismiss overlay, switch to blocked app B, verify overlay appears immediately for B, then continues during usage
- [ ] T016 [P] Test app backgrounding: enable setting, open blocked app, dismiss overlay, background app, return to app, verify session continues (not reset) and overlay timing continues from when left
- [ ] T017 [P] Test service restart: enable setting, open blocked app, dismiss overlay, restart service, verify session state is restored correctly and overlay continues during usage
- [ ] T018 [P] Test with different interruption intervals: verify overlay appears at correct intervals (5 min, 10 min, 30 min) during continued usage
- [ ] T019 [P] Test with interval set to 0: verify overlay respects minimum 20-second interval for "during usage" scenarios
- [ ] T020 Remove or reduce diagnostic logging added in Phase 1 if no longer needed, keeping only essential logs in `android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt`
- [ ] T021 [P] Update documentation if any behavior changes are made in `specs/007-fix-overlay-during-usage/quickstart.md`
- [ ] T022 Run manual test flow from `specs/007-fix-overlay-during-usage/quickstart.md` to validate all acceptance scenarios

---

## Dependencies & Execution Order

### Phase Dependencies

- **Diagnostic Logging (Phase 1)**: No dependencies - can start immediately
- **User Story 1 (Phase 2)**: Depends on Phase 1 completion - need logs to understand issue before fixing
- **User Story 2 (Phase 3)**: Can start after Phase 1 - verification task, but benefits from Phase 2 completion
- **Edge Cases & Polish (Phase 4)**: Depends on Phase 2 and Phase 3 completion

### User Story Dependencies

- **User Story 1 (P1)**: Can start after diagnostic logging (Phase 1) - Core bug fix
- **User Story 2 (P2)**: Can start after diagnostic logging (Phase 1) - Verification task, but works best after US1 is fixed

### Within Each User Story

- Diagnostic logging before fixes
- Review logs before implementing fixes
- Test after each fix
- Story complete before moving to next priority

### Parallel Opportunities

- All diagnostic logging tasks marked [P] can run in parallel (T001-T005)
- Edge case tests marked [P] can run in parallel (T015-T019)
- Documentation tasks marked [P] can run in parallel

---

## Parallel Example: Diagnostic Logging Phase

```bash
# Launch all diagnostic logging tasks together (different files):
Task: "Add logging for preference reading in HesnMonitorService.kt"
Task: "Add logging for session state calculation in HesnMonitorService.kt"
Task: "Add logging for 'during usage' branch entry in HesnMonitorService.kt"
Task: "Add logging for preference sync in storage_service.dart"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Diagnostic Logging
2. Analyze logs to identify root cause
3. Complete Phase 2: User Story 1 (fix the bug)
4. **STOP and VALIDATE**: Test User Story 1 independently
5. Deploy/demo if ready

### Incremental Delivery

1. Complete Diagnostic Logging → Understand issue
2. Fix User Story 1 → Test independently → Deploy/Demo (MVP!)
3. Verify User Story 2 → Test independently → Deploy/Demo
4. Handle Edge Cases → Test independently → Deploy/Demo
5. Each phase adds value without breaking previous work

### Debugging Strategy

1. Add comprehensive logging (Phase 1)
2. Test with logging enabled to capture actual behavior
3. Analyze logs to identify root cause
4. Implement targeted fix based on logs
5. Test fix with logging to verify resolution
6. Remove unnecessary logs, keep essential ones

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- This is a bug fix - focus on minimal changes to resolve the issue
- Diagnostic logging is critical to understand the root cause before fixing
- Verify each fix with manual testing before moving to next task
- Keep logs during development, remove unnecessary ones in polish phase
- Test edge cases to ensure robust behavior
