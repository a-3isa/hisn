# Tasks: Crashlytics Full-Coverage Audit & Fix

**Input**: Design documents from `/specs/013-crashlytics-audit/`
**Prerequisites**: plan.md ✓, spec.md ✓, research.md ✓, data-model.md ✓, quickstart.md ✓

**Tests**: Not requested — this is an instrumentation feature verified by manual release-build inspection against the Crashlytics dashboard.

**Organization**: Tasks are grouped by user story. US1 global handlers are already wired; tasks focus on the four confirmed gaps from research.md.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to
- Exact file paths included in every task description

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Add the `setKey()` helper to `ErrorHandler` — prerequisite used by US1, US2, and US3 tasks.

- [x] T001 Add `static void setKey(String key, dynamic value)` to `lib/utils/error_handler.dart` — mirrors the `_logToCrashlytics` guard pattern: returns early if `Firebase.apps.isEmpty`, wraps `FirebaseCrashlytics.instance.setCustomKey(key, value.toString())` in `unawaited(…catchError((_) {}))`, calls `_tryConfigureCrashlyticsCollection()` first

**Checkpoint**: `ErrorHandler.setKey()` is available for all downstream tasks

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: No additional foundational blockers beyond T001. Research confirmed all four global Dart error handlers (`FlutterError.onError`, `PlatformDispatcher.instance.onError`, `runZonedGuarded`, isolate listener) are already correctly wired in `lib/utils/error_handler.dart`. No changes needed there.

**⚠️ CRITICAL**: T001 must complete before any Phase 3+ task that calls `ErrorHandler.setKey()`.

---

## Phase 3: User Story 1 — Global Dart Error Capture (Priority: P1) 🎯 MVP

**Goal**: Close the one remaining gap in global error capture — the background FCM handler entry point — and add `firebase_init` state key so startup crashes include init context.

**Independent Test**: Trigger a throw inside `_firebaseMessagingBackgroundHandler` in a release build. Confirm a fatal/non-fatal event with `firebase_init` key appears in the Crashlytics dashboard.

### Implementation for User Story 1

- [x] T002 [US1] Wrap `_firebaseMessagingBackgroundHandler` body in `runZonedGuarded` in `lib/main.dart` — the handler already calls `Firebase.initializeApp()`; add `runZonedGuarded(() async { … }, (error, stack) => ErrorHandler.reportFatalError('Background FCM handler error', error: error, stackTrace: stack))` around the handler body; preserve the existing `kDebugMode` debug print block inside the zone
- [x] T003 [US1] Add `firebase_init` custom key tracking in `lib/main.dart` — in `_HesnAppLoaderState._initializeBackgroundServices()`: call `ErrorHandler.setKey('firebase_init', 'pending')` before `FirebaseService().safeInitialize()`, call `ErrorHandler.setKey('firebase_init', 'success')` in the success path, call `ErrorHandler.setKey('firebase_init', 'failed')` in the catch block (before `ErrorHandler.logError`)

**Checkpoint**: Background FCM errors are captured; all crash reports include firebase_init state

---

## Phase 4: User Story 2 — Non-Fatal Handled Exception Reporting (Priority: P2)

**Goal**: Convert unconditional `print()` calls for observable state transitions and errors in service files to `ErrorHandler.logInfo()` so they produce Crashlytics breadcrumbs in production. High-frequency verbose debug logs become `if (kDebugMode) debugPrint()`.

**Independent Test**: In a release build, disable network and trigger a content sync. Confirm a non-fatal event + breadcrumbs with `[CONTENT]` and `[LOC]` prefixes appear in Crashlytics.

### Implementation for User Story 2

- [x] T004 [P] [US2] Fix `lib/services/location_service.dart` — replace the three bare `print()` calls (lines ~50, ~63, ~74) with `ErrorHandler.logInfo('location_service: …')` using descriptive messages matching their current text (e.g., `'[LOC] Location services disabled'`, `'[LOC] Location permission denied'`, `'[LOC] Location permission permanently denied'`); these are state transitions worth seeing in production reports

- [x] T005 [P] [US2] Fix `lib/services/content_initializer.dart` — convert the six state-transition `print()` calls (~lines 25, 41, 63, 67) to `ErrorHandler.logInfo()` with `[CONTENT]` prefix (e.g., `'[CONTENT] Starting local content load'`, `'[CONTENT] Background API sync started'`, `'[CONTENT] Content updated'`, `'[CONTENT] API returned empty content — possible data issue'`); leave the debug-only intermediate prints (~lines 48, 55) as `if (kDebugMode) debugPrint(...)`

- [x] T006 [P] [US2] Fix `lib/services/app_monitor_service.dart` — convert state-transition `print()` calls to `ErrorHandler.logInfo()` with `[MONITOR]` prefix for: monitoring started/stopped events, "platform channel not available" messages, method call handler setup, and permission grant result; leave the high-frequency per-call verbose prints (e.g., "already monitoring local check") as `if (kDebugMode) debugPrint(...)` to avoid log buffer spam

- [x] T007 [P] [US2] Fix `lib/services/database_service.dart` — convert migration-related `print()` calls (~lines 431, 478) and index-creation prints (~lines 259, 369, 389) to `ErrorHandler.logInfo()` with `[DB]` prefix; leave the verbose query/cache hit prints as `if (kDebugMode) debugPrint(...)` (these fire too frequently to include in crash breadcrumbs)

- [x] T008 [P] [US2] Fix `lib/services/adhkar_service.dart` — convert all unconditional `print()` calls to `if (kDebugMode) debugPrint(...)` throughout the file; these are high-frequency counter load/reset/reload logs that would spam the Crashlytics log buffer without adding signal; no `ErrorHandler.logInfo()` needed here

**Checkpoint**: Production builds produce Crashlytics breadcrumbs for location, content sync, app monitoring, and database migration events

---

## Phase 5: User Story 4 — iOS Native Crash Capture Verification (Priority: P2)

**Goal**: Add the missing dSYM upload Run Script build phase to the Xcode project so that native iOS crash stack traces are symbolicated (human-readable) in the Crashlytics dashboard.

**Independent Test**: Produce a release iOS build; check Crashlytics dashboard to confirm a test crash shows function names and line numbers instead of memory addresses.

### Implementation for User Story 4

- [x] T009 [US4] Add Crashlytics dSYM upload Run Script build phase to `ios/Runner.xcodeproj/project.pbxproj` — open the Xcode project (or edit project.pbxproj directly) and add a Run Script phase after the "Compile Sources" phase with: shell `/bin/sh`, script body `"${PODS_ROOT}/FirebaseCrashlytics/upload-symbols" -gsp "${PROJECT_DIR}/Runner/GoogleService-Info.plist" -p ios "${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}"`, input files `${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Resources/DWARF/${TARGET_NAME}` and `$(SRCROOT)/$(BUILT_PRODUCTS_DIR)/$(INFOPLIST_PATH)`, output files empty (to prevent Xcode from skipping the phase); set "Run script only when installing" to YES so it only fires on archive/release builds

**Checkpoint**: Next release build uploads dSYMs automatically; native crashes are symbolicated

---

## Phase 6: User Story 3 — Diagnostic Context & Breadcrumbs (Priority: P3)

**Goal**: Add `setCustomKey` calls at critical state transitions (screen navigation, API operations, background task entry) so crash reports carry enough context to identify root cause without additional log investigation.

**Independent Test**: Navigate Home → Quran screen → trigger a non-fatal error. Confirm Crashlytics report includes `current_screen: "quran"`, `last_api_op`, and breadcrumbs with `[NAV]` prefix.

### Implementation for User Story 3

- [x] T010 [P] [US3] Add screen navigation custom key in `lib/main.dart` — in `_HesnAppLoaderState._initializeBackgroundServices()`, after `_showOnboarding` state is determined, call `ErrorHandler.setKey('current_screen', _showOnboarding ? 'onboarding' : 'home')` to capture the initial screen; add a comment referencing the key schema in data-model.md

- [x] T011 [P] [US3] Add `current_screen` key to navigation transitions in `lib/services/overlay_navigation_handler.dart` — at the start of each navigation handler branch (before pushing routes), call `ErrorHandler.setKey('current_screen', '<screen_name>')` matching the route/content type being navigated to (e.g., `'quran'`, `'adhkar_detail'`, `'surah'`); use the content type string already available in the navigation logic

- [x] T012 [P] [US3] Add `last_api_op` and `last_api_status` keys in `lib/services/content_initializer.dart` — before each API fetch call, set `ErrorHandler.setKey('last_api_op', 'content_fetch')` or `'quran_fetch'` / `'supplications_fetch'` as appropriate; in the success path set `ErrorHandler.setKey('last_api_status', 'success')`; in catch blocks set `ErrorHandler.setKey('last_api_status', 'error:${e.runtimeType}')` before the existing `ErrorHandler.logError` call

- [x] T013 [P] [US3] Add `bg_task` key in `lib/main.dart` background FCM handler — at the start of the handler (inside the `runZonedGuarded` zone added in T002), call `ErrorHandler.setKey('bg_task', 'fcm_background')` so crash reports from background message handling identify their origin

- [x] T014 [P] [US3] Add `onboarding_complete` key in `lib/main.dart` — after `StorageService.isOnboardingComplete()` is called (~line 210 in `_initializeBackgroundServices`), call `ErrorHandler.setKey('onboarding_complete', !_showOnboarding)` to capture onboarding state in all subsequent reports

**Checkpoint**: Crash reports now include screen, API operation, background task, and onboarding context keys

---

## Phase 7: Polish & Verification

**Purpose**: Final validation and any residual cleanup

- [x] T015 [P] Run quickstart.md verification steps — verify T001–T014 against each acceptance scenario in `specs/013-crashlytics-audit/quickstart.md`: (1) global error handlers still active, (2) dSYM upload fires on release build, (3) custom keys appear in a test report, (4) breadcrumbs include `[NAV]`, `[API]`, `[CONTENT]` entries, (5) zero events produced in debug mode
- [x] T016 [P] Update checklist `specs/013-crashlytics-audit/checklists/requirements.md` — mark all items verified after T015 passes; note any remaining limitations per the research.md "silent failure" observations

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies — start immediately
- **Foundational (Phase 2)**: No work items; gate passes when T001 is complete
- **US1 (Phase 3)**: Depends on T001 (setKey helper)
- **US2 (Phase 4)**: T004–T008 have no dependency on T001 (they use `ErrorHandler.logInfo`, not `setKey`) — can start in parallel with Phase 3
- **US4 (Phase 5)**: No dependency on any other phase — fully independent
- **US3 (Phase 6)**: Depends on T001 (`setKey` helper must exist)
- **Polish (Phase 7)**: Depends on all phases complete

### User Story Dependencies

- **US1 (P1)**: Depends on T001 only
- **US2 (P2)**: Independent — can start at any time (no setKey calls)
- **US4 (P2)**: Fully independent — Xcode project edit, no Dart dependencies
- **US3 (P3)**: Depends on T001

### Parallel Opportunities Within Phases

- T004, T005, T006, T007, T008 (Phase 4 / US2): All touch different files — fully parallel
- T010, T011, T012, T013, T014 (Phase 6 / US3): All touch different files — fully parallel
- T015, T016 (Phase 7): Both can run in parallel

---

## Parallel Example: User Story 2

```
# All US2 tasks touch different files — run in parallel:
Task T004: lib/services/location_service.dart
Task T005: lib/services/content_initializer.dart
Task T006: lib/services/app_monitor_service.dart
Task T007: lib/services/database_service.dart
Task T008: lib/services/adhkar_service.dart
```

## Parallel Example: User Story 3

```
# All US3 tasks touch different files — run in parallel:
Task T010: lib/main.dart (initial screen key)
Task T011: lib/services/overlay_navigation_handler.dart
Task T012: lib/services/content_initializer.dart
Task T013: lib/main.dart background handler (inside T002's zone)
Task T014: lib/main.dart onboarding key
```

> Note: T010, T013, T014 all touch `lib/main.dart` — complete these sequentially or in one pass.

---

## Implementation Strategy

### MVP First (US1 Only — 2 tasks)

1. T001: Add `setKey()` helper to `lib/utils/error_handler.dart`
2. T002: Wrap background FCM handler in `lib/main.dart`
3. T003: Add `firebase_init` key in `lib/main.dart`
4. **STOP and VALIDATE**: Trigger a background FCM error in release build — confirm it appears in Crashlytics with `firebase_init` key

### Incremental Delivery

1. T001 → T002–T003 (US1): Background error capture fixed ✓
2. T004–T008 (US2): Breadcrumb coverage in service files ✓
3. T009 (US4): Native iOS symbolication fixed ✓
4. T010–T014 (US3): Crash context keys added ✓
5. T015–T016 (Polish): Verified and documented ✓

---

## Notes

- [P] tasks = different files, no shared dependencies
- T009 (dSYM build phase) is the highest-impact single change — do it early
- US2 tasks (T004–T008) have no Dart prerequisites — they can begin immediately alongside T001
- Avoid converting high-frequency adhkar counter logs to `logInfo` — Crashlytics log buffer is capped at 64 entries per session
- All changes are additive — no existing behavior is modified
- Commit after each task or logical group; each phase is independently deployable
