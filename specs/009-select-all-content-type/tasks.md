# Tasks: Select All and Content Type Integration

**Input**: Design documents from `specs/009-select-all-content-type/`  
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Organization**: Tasks are grouped by user story so each story can be implemented and tested independently.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[US1]/[US2]**: User story (Select All on App Selection / Content Type Fully Respected)
- Include exact file paths in descriptions

## Path Conventions

- **Flutter project**: `lib/`, `test/` at repository root (d:\hisn)

---

## Phase 1: Setup

**Purpose**: Confirm project is ready for feature work; no new packages.

- [x] T001 Verify project structure: lib/screens/app_selection_screen.dart, lib/services/content_scheduler.dart, lib/l10n/app_en.arb and app_ar.arb exist and Flutter runs from repo root

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Ensure existing persistence and content paths are intact before changing behavior.

**⚠️ CRITICAL**: No user story work should begin until this phase is complete.

- [x] T002 Verify StorageService.saveBlockedApps, saveBlockedAppsListForNative, and loadBlockedApps in lib/services/storage_service.dart work with List<BlockedApp> and that app selection screen loads/saves selection (baseline; no schema change)
- [x] T003 Verify ContentScheduler in lib/services/content_scheduler.dart reads settings (isQuranEnabled, isAdhkarEnabled) in primary Quran/Adhkar paths and that fallback path currently uses ContentManager().allContent without filtering (document baseline for US2)

**Checkpoint**: Foundation verified — user story implementation can begin

---

## Phase 3: User Story 1 — Select All on App Selection (Priority: P1) — MVP

**Goal**: User can use a single "Select all" / "Deselect all" control on the app selection screen; selection is scoped to full or filtered list, persisted and synced to native; control is visible but disabled when list is empty or loading.

**Independent Test**: Open app selection, use Select all (or Deselect all), leave and return — selection state unchanged; overlay/native use the same set.

### Implementation for User Story 1

- [x] T004 [P] [US1] Add l10n keys app_selection_select_all and app_selection_deselect_all to lib/l10n/app_en.arb and lib/l10n/app_ar.arb with English and Arabic strings
- [x] T005 [US1] Add single toggle control in the app bar of lib/screens/app_selection_screen.dart that shows "Select all" when not all in-scope apps are selected and "Deselect all" when all in-scope are selected; scope = _filteredApps when search/filter is active, else _allApps
- [x] T006 [US1] Make the toggle enabled only when !_isLoading && _filteredApps.isNotEmpty; keep the control visible but disabled when list is empty or loading in lib/screens/app_selection_screen.dart
- [x] T007 [US1] On tap: if not all in-scope selected then add all in-scope package names to _selectedPackages else remove all in-scope from _selectedPackages; convert to BlockedApp list and call StorageService.saveBlockedApps, then StorageService.saveBlockedAppsListForNative with _selectedPackages.toList(), then AppMonitorService().updateBlockedApps and iOS applyShields if needed in lib/screens/app_selection_screen.dart
- [x] T008 [US1] Use AppLocalizations (e.g. l10n.appSelectionSelectAll, l10n.appSelectionDeselectAll) for the toggle label in lib/screens/app_selection_screen.dart; run flutter gen-l10n if needed so generated getters exist

**Checkpoint**: User Story 1 is complete; select all/deselect all works, persists, and syncs to native

---

## Phase 4: User Story 2 — Content Type Setting Fully Respected (Priority: P1)

**Goal**: Content type setting (Quran only, Adhkar only, Both) is respected in every content selection path, including the fallback path; when only one type is enabled and that type has no content, the other type may be shown as fallback.

**Independent Test**: Set content type to Quran only in Settings; trigger overlays/notifications — only Quran when available; set Adhkar only — only Adhkar when available; change setting and confirm it applies without restart.

### Implementation for User Story 2

- [x] T009 [US2] In lib/services/content_scheduler.dart in the fallback path that uses ContentManager().allContent, filter allContent by current settings (isQuranEnabled, isAdhkarEnabled) so only items of enabled type(s) are passed to _selectContent; when both enabled, pass all; when one enabled, filter to that type only
- [x] T010 [US2] In lib/services/content_scheduler.dart when only one content type is enabled and the filtered fallback pool for that type is empty, try scheduling the other type (e.g. if Quran only and no Quran in pool, try _scheduleAdhkarContent or equivalent) before giving up so fallback-to-other-type behavior is satisfied
- [x] T011 [US2] Confirm no other code path in lib/ displays or selects scheduled content without reading content type from settings; fix any path that bypasses content type. Candidate files: lib/main.dart, lib/services/overlay_navigation_handler.dart, lib/screens/intervention_overlay_screen.dart, lib/services/content_manager.dart, lib/services/content_scheduler.dart
- [x] T011b [US2] Verify content type preference is read on each schedule/display (no cached stale value); confirm change takes effect without app restart (FR-006)

**Checkpoint**: User Story 2 is complete; content type is single source of truth everywhere including fallback

---

## Phase 5: Polish & Verification

**Purpose**: Tests and quickstart verification.

- [x] T012 [P] Add or extend tests in test/screens/app_selection_screen_test.dart for select all / deselect all: scope (full vs filtered), visible-but-disabled when empty/loading, persistence after bulk action
- [x] T013 [P] Add or extend tests in test/services/content_scheduler_test.dart for content type filter in fallback path and fallback-to-other-type when selected type has no content
- [x] T014 Run quickstart.md verification steps (Select all flow and Content type flow) and record results

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies — start immediately
- **Phase 2 (Foundational)**: Depends on Phase 1 — blocks all user stories
- **Phase 3 (US1)**: Depends on Phase 2 — can start after T002, T003
- **Phase 4 (US2)**: Depends on Phase 2 — can start after Phase 2; independent of US1 (different files)
- **Phase 5 (Polish)**: Depends on Phase 3 and Phase 4 completion

### User Story Dependencies

- **User Story 1 (Select All)**: No dependency on US2; can be implemented first
- **User Story 2 (Content Type)**: No dependency on US1; can be implemented in parallel with US1 if desired

### Within Each User Story

- US1: T004 (l10n) before T008 (use l10n); T005–T007 can follow T004 in order (UI then behavior then persistence)
- US2: T009 then T010 (filter then fallback); T011 (audit) can run after T009/T010

### Parallel Opportunities

- T004 [P] can run in parallel with any other Phase 3 task after Phase 2
- T012 [P] and T013 [P] can run in parallel
- US1 and US2 can be worked in parallel by different implementers after Phase 2

---

## Parallel Example: User Story 1

```text
# After Phase 2:
T004: Add l10n keys (app_en.arb, app_ar.arb)
# Then:
T005: Add toggle control (app_selection_screen.dart)
T006: Enable/disable and visibility (app_selection_screen.dart)
T007: Tap handler and persist/sync (app_selection_screen.dart)
T008: Wire AppLocalizations (app_selection_screen.dart)
```

---

## Parallel Example: User Story 2

```text
# After Phase 2:
T009: Filter fallback pool by content type (content_scheduler.dart)
T010: Fallback to other type when selected type empty (content_scheduler.dart)
T011: Audit other paths (lib/)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1 and Phase 2
2. Complete Phase 3 (US1)
3. **STOP and VALIDATE**: Run independent test for US1 (select all/deselect all, persist, sync)
4. Optionally run T012 and quickstart Select all steps

### Incremental Delivery

1. Phase 1 + Phase 2 → foundation ready
2. Add US1 → validate Select all independently → MVP
3. Add US2 → validate Content type independently → full feature
4. Phase 5 → tests and quickstart

### Parallel Team Strategy

- After Phase 2: Developer A does Phase 3 (US1), Developer B does Phase 4 (US2)
- Then Phase 5 together or in parallel (T012, T013, T014)

---

## Notes

- [P] = parallelizable where noted; [US1]/[US2] = story for traceability
- Each user story is independently testable per spec
- Commit after each task or logical group
- quickstart.md: `specs/009-select-all-content-type/quickstart.md`
