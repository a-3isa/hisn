# Tasks: Prayer Widget Refresh Button

**Input**: Design documents from `/specs/011-prayer-widget-refresh/`  
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: Not requested in the feature specification; manual verification per quickstart.md.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2)
- Include exact file paths in descriptions

## Path Conventions

- **Mobile (this feature)**: `lib/` at repository root (Flutter); paths relative to repo root, e.g. `lib/widgets/prayer_times_widget.dart`, `lib/l10n/app_en.arb`.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Verify environment and that no new dependencies are required.

- [x] T001 Verify feature branch 011-prayer-widget-refresh is checked out and Flutter project at repo root builds (e.g. `flutter pub get`); no new pub dependencies required per plan.md

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Confirm existing services support the refresh flow before changing the widget.

**⚠️ CRITICAL**: No user story work should begin until this phase is complete.

- [x] T002 Confirm PrayerServiceHelper.getCurrentLocation, StorageService.savePrayerSettings/loadPrayerSettings, and PrayerService().getTodayPrayerTimes() exist and support the refresh flow per specs/011-prayer-widget-refresh/contracts/refresh-action-flow.yaml (lib/services/prayer_service_helper.dart, lib/services/storage_service.dart, lib/services/prayer_service.dart)

**Checkpoint**: Foundation verified — user story implementation can begin

---

## Phase 3: User Story 1 — Manual Refresh After Location Change (Priority: P1) — MVP

**Goal**: User can tap a refresh icon on the prayer widget; app fetches current location when available, updates stored location, recalculates prayer times, and shows updated times with loading feedback and single in-flight guard.

**Independent Test**: Open home screen, tap refresh on prayer widget; see loading then updated prayer times (or times from stored location if current location unavailable); rapid taps do not trigger multiple refreshes.

### Implementation for User Story 1

- [x] T003 [P] [US1] Add refresh icon button (e.g. Icons.refresh_rounded) in the prayer widget header row next to the existing time icon in lib/widgets/prayer_times_widget.dart
- [x] T004 [US1] Add _isRefreshing bool state and guard in refresh handler so only one refresh runs at a time (ignore taps while _isRefreshing) in lib/widgets/prayer_times_widget.dart
- [x] T005 [US1] Implement refresh handler in lib/widgets/prayer_times_widget.dart: get device location via PrayerServiceHelper.getCurrentLocation() or LocationService().determinePosition() as fallback; if position available build PrayerTimeSettings with new lat/lng from loadPrayerSettings, call StorageService.savePrayerSettings(settings); then call existing _loadData(); set _isRefreshing = false in finally
- [x] T006 [US1] Show loading or disabled state on refresh icon while _isRefreshing is true (e.g. small CircularProgressIndicator or disabled IconButton) in lib/widgets/prayer_times_widget.dart

**Checkpoint**: User Story 1 complete — manual refresh with location update and loading state works; can validate via quickstart steps 1 and 4

---

## Phase 4: User Story 2 — Clear Feedback and Error Handling (Priority: P2)

**Goal**: When refresh fails (no location and no stored location, or calculation error), user sees a localized SnackBar and widget remains in a consistent state.

**Independent Test**: Trigger refresh when location is unavailable and no stored location (or force calculation error); see SnackBar with localized message; switch app language and confirm message is localized.

### Implementation for User Story 2

- [x] T007 [P] [US2] Add localized strings for refresh failure (e.g. prayerWidgetRefreshLocationUnavailable, prayerWidgetRefreshFailed) in lib/l10n/app_en.arb and lib/l10n/app_ar.arb; run codegen if required (e.g. flutter gen-l10n)
- [x] T008 [US2] In refresh handler in lib/widgets/prayer_times_widget.dart: on failure (no position and no valid stored location, or getTodayPrayerTimes returns null) show SnackBar via ScaffoldMessenger.of(context).showSnackBar with localized message from AppLocalizations; use SnackBarBehavior.floating to match app theme

**Checkpoint**: User Stories 1 and 2 complete — refresh with success and failure feedback; can validate via quickstart steps 2, 3, and 5

---

## Phase 5: Polish & Cross-Cutting Concerns

**Purpose**: Verification and documentation.

- [x] T009 Run quickstart.md verification steps (specs/011-prayer-widget-refresh/quickstart.md) and document results (e.g. in a comment in tasks.md or in a short verification note)

**Verification note**: Implementation complete. Manual verification: run `flutter run`, open home screen with prayer widget visible, tap refresh icon (header) — loading spinner then updated times; rapid taps ignored; on failure (e.g. location off) SnackBar shows localized message. Full steps in quickstart.md.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies — can start immediately
- **Foundational (Phase 2)**: Depends on Setup — confirms existing code supports the flow; blocks user story implementation
- **User Story 1 (Phase 3)**: Depends on Foundational — implements refresh icon, guard, handler, and loading state
- **User Story 2 (Phase 4)**: Depends on User Story 1 — adds failure SnackBar and l10n; can be done after T006
- **Polish (Phase 5)**: Depends on Phase 4 completion

### User Story Dependencies

- **User Story 1 (P1)**: No dependency on US2; implements core refresh flow
- **User Story 2 (P2)**: Builds on US1 refresh handler; adds failure path and l10n

### Within Each User Story

- US1: T003 (icon) and T004 (state/guard) can be done in either order; T005 (handler) needs both; T006 (loading state) needs T003 and T004
- US2: T007 (l10n) can run in parallel with any US1 task; T008 (SnackBar) needs T005 and T007

### Parallel Opportunities

- T003 [P] can run in parallel with T004 (same file but distinct concerns: UI vs state)
- T007 [P] is in different files (l10n) and can run in parallel with US1 tasks
- After T002, T003 and T007 can be done in parallel

---

## Parallel Example: User Story 1

```text
# After Phase 2:
T003: Add refresh icon in lib/widgets/prayer_times_widget.dart
T004: Add _isRefreshing state and guard in lib/widgets/prayer_times_widget.dart
# Then:
T005: Implement refresh handler (depends on T003, T004)
T006: Add loading state on icon (depends on T003, T004)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (T001)
2. Complete Phase 2: Foundational (T002)
3. Complete Phase 3: User Story 1 (T003–T006)
4. **STOP and VALIDATE**: Run quickstart steps 1 and 4 (happy path, debounce)
5. Deploy/demo if ready

### Incremental Delivery

1. Setup + Foundational → T001, T002
2. Add User Story 1 (T003–T006) → Test manually → MVP
3. Add User Story 2 (T007–T008) → Test failure path and localization
4. Polish (T009) → Run full quickstart

### Task Count Summary

| Phase              | Task IDs | Count |
|--------------------|----------|-------|
| Setup              | T001     | 1     |
| Foundational       | T002     | 1     |
| User Story 1 (P1)  | T003–T006| 4     |
| User Story 2 (P2)  | T007–T008| 2     |
| Polish             | T009     | 1     |
| **Total**          |          | **9** |

---

## Notes

- [P] tasks = different files or non-overlapping changes; avoid editing the same region in parallel
- [US1]/[US2] map to spec.md user stories for traceability
- Each user story is independently testable per quickstart.md
- Commit after each task or logical group (e.g. after T006 for US1)
- Refresh icon is only shown when the widget is visible (widget already hides when prayer disabled via SizedBox.shrink() when _prayerTimes == null)
