# Tasks: Core Flows

**Input**: Design documents from `/specs/001-core-flow/`
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Organization**: Tasks grouped by phase (architecture setup → migration → foundational → user stories). Architecture refactor per plan: Riverpod, get_it+injectable, SharedPreferences-only, phased with feature flags.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1–US7)
- Include exact file paths in descriptions

## Path Conventions

- **Flutter**: `lib/`, `packages/quran_library/`
- **Android**: `android/app/src/main/kotlin/com/ahmed/hisn/`
- **iOS**: `ios/Runner/`
- **Tests**: `test/`

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Add architecture dependencies and feature flags per plan.md

- [X] T001 Add Riverpod, get_it, injectable to pubspec.yaml and run flutter pub get
- [X] T002 [P] Create lib/injection.dart with @InjectableInit() and configureDependencies() per injectable setup
- [X] T003 [P] Create lib/providers/ directory and feature-flags provider (e.g. useRiverpod, useSharedPreferencesOnly) in lib/providers/feature_flags.dart
- [X] T004 [P] Verify project structure (lib/, packages/, android/, ios/) and SharedPreferences keys in android Constants.kt per contracts/shared-preferences-bridge.yaml
- [X] T005 [P] Verify ContentItem schema in lib/models/content_item.dart matches contracts/content-item-schema.json
- [X] T006 Run dart run build_runner build --delete-conflicting-outputs for injectable code generation

---

## Phase 2: Architecture Migration

**Purpose**: Migrate to Riverpod, get_it, SharedPreferences-only; phased via feature flags

**⚠️ CRITICAL**: Must complete before flow work; use feature flags for gradual rollout

- [X] T007 Migrate StorageService from Hive to SharedPreferences-only in lib/services/storage_service.dart (settings, bookmarks, indices as JSON)
- [X] T008 Remove Hive and hive_flutter dependencies; remove Hive.init() and box references from lib/main.dart
- [X] T009 Register StorageService, ContentScheduler, DatabaseService, etc. in get_it via @injectable in lib/injection.dart and service files
- [X] T010 Create Riverpod providers for progress, settings, last-read-chunk in lib/providers/
- [X] T011 Migrate HomeScreen from GetX to Riverpod (replace GetBuilder/Obx with Consumer/ref.watch) in lib/screens/home_screen.dart
- [X] T012 Migrate SettingsScreen from GetX to Riverpod in lib/screens/settings_screen.dart
- [X] T013 Migrate remaining screens (onboarding, intervention_overlay, etc.) from GetX to Riverpod
- [X] T014 Call configureDependencies() in main() before runApp; wrap app with ProviderScope in lib/main.dart
- [X] T015 Gate new architecture behind feature flag; ensure fallback to GetX/Hive when flag off until migration complete

**Checkpoint**: Architecture migrated; feature flag toggles new vs old; both paths functional

---

## Phase 3: Foundational (Quran Progress Sync – Flow 5)

**Purpose**: Single source of truth for Quran progress; all flows depend on this

**⚠️ CRITICAL**: No user story work can begin until progress sync is correct

- [X] T016 Ensure StorageService.getLastDisplayedIndex() reads flutter.quran_last_displayed_index in lib/services/storage_service.dart
- [X] T017 Ensure StorageService.getQuranPrefetchIndex() reads flutter.quran_content_index in lib/services/storage_service.dart
- [X] T018 Ensure StorageService.setLastReadFromVerse() writes last_displayed_index and prefetch_index from chunk end in lib/services/storage_service.dart
- [X] T019 Ensure ContentManager.kt onQuranChunkDisplayed() writes last_displayed_index and prefetch_index on overlay display in android/.../ContentManager.kt
- [X] T020 Ensure DatabaseService.getChunk() returns chunk with endAyahNum from Quran DB chunks column in lib/services/database_service.dart
- [X] T021 Ensure ContentScheduler schedules next chunk from prefetch_index and advances after display in lib/services/content_scheduler.dart
- [X] T022 Verify progress writes complete in <100ms (sync SharedPreferences, no heavy async chains) in lib/services/storage_service.dart

**Checkpoint**: Progress sync ready – last_displayed_index and prefetch_index flow correctly between Flutter, overlay, and home

---

## Phase 4: User Story 1 – Home Screen Continue Reading (Flow 1) 🎯 MVP

**Goal**: User sees "Continue Reading" card with last chunk; tapping navigates to reader at that position

**Independent Test**: Open app → card shows last chunk → tap → reader opens at correct page → return to home → card updates

- [X] T023 [US1] Ensure HomeScreen loads last_displayed_index on init and fetches chunk via DatabaseService.getChunk() in lib/screens/home_screen.dart
- [X] T024 [US1] Ensure "Continue Reading" card displays chunk reference (e.g. "Al-Baqarah 10-12"), last verse preview, Arabic decoration in lib/screens/home_screen.dart
- [X] T025 [US1] Ensure tapping card navigates to Quran reader at page containing displayed verse with scroll-to-verse in lib/screens/home_screen.dart
- [X] T026 [US1] Ensure HomeScreen refreshes card on return from reader (didPopNext / visibility) in lib/screens/home_screen.dart
- [X] T027 [US1] Ensure OverlayNavigationHandler opens reader at chunk when "Go to Source" tapped (Android) in lib/services/overlay_navigation_handler.dart

**Checkpoint**: Home "Continue Reading" shows correct chunk and navigates correctly

---

## Phase 5: User Story 2 – Quran Reader Progress (Flow 4)

**Goal**: Reader commits progress on exit; bookmark commits immediately; progress saved as chunk start

**Independent Test**: Open reader → read → exit → home shows new position; OR long-press verse → Set Last Read → home updates

- [X] T028 [US2] Ensure Quran reader (quran_library) reports current page/verse to app on exit in packages/quran_library/ and lib/
- [X] T029 [US2] Ensure app converts verse to chunk start and calls StorageService.setLastReadFromVerse() on reader exit in lib/
- [X] T030 [US2] Ensure explicit "Set Last Read" bookmark commits immediately (same path) in packages/quran_library/
- [X] T031 [US2] Ensure progress is saved as start of current chunk containing verse per data-model.md in lib/services/storage_service.dart
- [X] T032 [US2] Ensure ContentScheduler syncs prefetch_index with native after reader updates in lib/services/content_scheduler.dart

**Checkpoint**: Reader exit and bookmark correctly update progress; no drift

---

## Phase 6: User Story 3 – Intervention Overlay (Flow 2, Android)

**Goal**: Overlay shows pre-scheduled chunk; records display; advances progress; "Go to Source" opens reader

**Independent Test**: Open blocked app → overlay shows next chunk → dismiss or Go to Source → progress advances; home reflects

- [X] T033 [US3] Ensure HesnMonitorService prefetches from ContentManager using prefetched content for instant display in android/.../HesnMonitorService.kt
- [X] T034 [US3] Ensure OverlayService displays pre-scheduled content (Arabic, reference, transliteration) and calls onQuranChunkDisplayed on show in android/.../OverlayService.kt
- [X] T035 [US3] Ensure "Go to Source" appears for Quran (always) and Adhkar (Fajr–Dhuhr, Asr–Maghrib) per spec in android/.../OverlayService.kt
- [X] T036 [US3] Ensure MainActivity requests Flutter to schedule next content when overlay shown (ACTION_OVERLAY_SHOWN) in android/.../MainActivity.kt
- [X] T037 [US3] Ensure ContentScheduler responds to overlay-shown event and writes next scheduled_content in lib/services/content_scheduler.dart

**Checkpoint**: Overlay shows correct chunk, advances progress, Go to Source works

---

## Phase 7: User Story 4 – Content Notification (Flow 3, iOS)

**Goal**: Notification shows next chunk when app backgrounded; tap opens reader; dismiss advances progress

**Independent Test**: Background app → notification appears → tap → app opens at chunk; OR dismiss → progress advances

- [X] T038 [US4] Ensure iOS NotificationManager fetches next content from scheduled_content or prefetch_index in ios/Runner/NotificationManager.swift
- [X] T039 [US4] Ensure notification displays Arabic chunk + reference; title "القرآن الكريم" or "حِصْن المُسلم" in ios/Runner/NotificationManager.swift
- [X] T040 [US4] Ensure notification tap opens app and navigates to Quran reader at chunk (or Adhkar detail) in ios/Runner/
- [X] T041 [US4] Ensure notification dismiss records chunk displayed and advances prefetch_index (SharedPreferences/iOS equivalent) in ios/Runner/
- [X] T042 [US4] Ensure ContentScheduler or equivalent pre-schedules next chunk for iOS notifications in lib/services/content_scheduler.dart

**Checkpoint**: iOS notifications show correct chunk; tap and dismiss update progress

---

## Phase 8: User Story 5 – Service Lifecycle (Flow 6)

**Goal**: Services start on app launch/boot; restart on failure; graceful degradation on low memory

**Independent Test**: Launch app → services run; force-stop service → BootWorker restarts; low memory → non-critical pause

- [X] T043 [US5] Ensure BootWorker restarts HesnMonitorService and related services on failure in android/.../BootWorker.kt
- [X] T044 [US5] Ensure ServiceRestartReceiver handles service-restart events in android/.../ServiceRestartReceiver.kt
- [X] T045 [US5] Ensure prayer scheduler remains active on low memory; content pre-scheduling can pause per spec in lib/services/ and android/
- [X] T046 [US5] Ensure services communicate via event bus (no shared mutable state) in lib/services/

**Checkpoint**: Services run reliably; restart on failure; graceful degradation

---

## Phase 9: User Story 6 – Settings & Preferences (Flow 7)

**Goal**: Settings changes propagate to content scheduler, frequency manager, prayer service

**Independent Test**: Change frequency → overlay interval updates; disable Quran → overlay/notification excludes Quran

- [X] T047 [US6] Ensure Settings screen persists Content Preferences (Quran/Adhkar) to SharedPreferences in lib/screens/settings_screen.dart
- [X] T048 [US6] Ensure ContentScheduler reads content_enabled_quran/content_enabled_adhkar when selecting next content in lib/services/content_scheduler.dart
- [X] T049 [US6] Ensure FrequencyManager reads interruption_interval_minutes and applies to overlay timing in lib/services/frequency_manager.dart
- [X] T050 [US6] Ensure prayer service recalculates on location/calculation method change in lib/services/prayer_service.dart

**Checkpoint**: Settings changes apply to all affected services

---

## Phase 10: User Story 7 – Onboarding & Permissions (Flow 8)

**Goal**: First launch shows onboarding; permissions requested; permission status card if missing

**Independent Test**: Fresh install → onboarding → grant/skip permissions → home with status card if needed

- [X] T051 [US7] Ensure OnboardingScreen shows feature overview and permission explanations in lib/screens/onboarding_screen.dart
- [X] T052 [US7] Ensure permission request flow: notification, usage access (Android), overlay (Android), location in lib/screens/onboarding_screen.dart
- [X] T053 [US7] Ensure PermissionExplanationDialog explains why each permission is needed in lib/widgets/permission_explanation_dialog.dart
- [X] T054 [US7] Ensure home screen shows permission status card when permissions missing in lib/screens/home_screen.dart

**Checkpoint**: Onboarding and permissions work; user can grant later from home

---

## Phase 11: Polish & Cross-Cutting Concerns

**Purpose**: Improvements across flows; remove GetX/Hive when feature flags fully enabled

- [ ] T055 Remove GetX dependency and all Get. references when Riverpod migration complete (BLOCKED: quran_library package requires Get for AudioCtrl/InternetConnectionService)
- [X] T056 Remove feature flags and enable new architecture by default when migration validated
- [X] T057 [P] Run quickstart.md validation: flutter run, verify key paths and flows in specs/001-core-flow/quickstart.md
- [X] T058 Ensure UI updates on progress change are silent (no toast/animation) per spec in lib/screens/home_screen.dart
- [X] T059 Verify zero drift: home, overlay, notification always show sequential chunks; run manual test script
- [X] T060 [P] Update .cursor/rules/specify-rules.mdc if tech stack changed via update-agent-context.ps1

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies
- **Phase 2 (Architecture Migration)**: Depends on Phase 1 – BLOCKS flow work
- **Phase 3 (Foundational)**: Depends on Phase 2 – BLOCKS user stories
- **Phase 4–10 (User Stories)**: All depend on Phase 3; can proceed in priority order or parallel
- **Phase 11 (Polish)**: Depends on desired user stories and migration complete

### User Story Dependencies

- **US1 (Flow 1)**: Depends on Phase 3 – No other story deps
- **US2 (Flow 4)**: Depends on Phase 3, US1
- **US3 (Flow 2)**: Depends on Phase 3, US1
- **US4 (Flow 3)**: Depends on Phase 3, US1
- **US5 (Flow 6)**: Depends on Phase 3 – Supports US3, US4
- **US6 (Flow 7)**: Depends on Phase 3 – Can run in parallel
- **US7 (Flow 8)**: Depends on Phase 1 – Onboarding; can run in parallel

### Parallel Opportunities

- T002, T003, T004, T005 within Phase 1
- US3, US4, US5, US6, US7 can be worked in parallel after Phase 3
- T057, T060 within Phase 11

---

## Implementation Strategy

### MVP First (Phases 1–4)

1. Phase 1: Setup (Riverpod, get_it, injectable, feature flags)
2. Phase 2: Architecture migration (SharedPreferences-only, Riverpod, get_it)
3. Phase 3: Foundational (progress sync)
4. Phase 4: US1 – Home Continue Reading
5. **STOP and VALIDATE**: Test home → reader → home flow
6. Demo MVP

### Incremental Delivery

1. Setup + Architecture migration → New stack ready
2. Foundational → Progress sync ready
3. US1 → Home Continue Reading (MVP)
4. US2–US7 → Remaining flows
5. Phase 11 → Polish, remove legacy (GetX, Hive)

### Suggested MVP Scope

**Phases 1–4** (T001–T027): Setup + Architecture + Progress Sync + Home Continue Reading

---

## Notes

- [P] tasks = different files, no cross-task dependencies
- [Story] label maps task to flow for traceability
- Feature flags enable phased rollout; remove when migration validated
- Spec does not request TDD; no mandatory test tasks included
- All paths relative to repo root (e.g. lib/services/storage_service.dart)
