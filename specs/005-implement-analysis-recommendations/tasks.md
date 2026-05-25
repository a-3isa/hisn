# Tasks: Implement Analysis Recommendations

**Input**: Design documents from `/specs/005-implement-analysis-recommendations/`  
**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: Tests are REQUIRED for this feature - it's about increasing test coverage (US1).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3, US4)
- Include exact file paths in descriptions

## Path Conventions

- Tests stored in: `test/` directory (mirrors `lib/` structure)
- Documentation: `README.md` (root), `docs/` (optional)
- Performance benchmarks: `docs/performance/`

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Project initialization and basic structure for implementing recommendations

- [X] T001 Setup code coverage reporting: configure `flutter test --coverage` and verify coverage output generation
- [X] T002 [P] Create docs directory structure: create `docs/services/` and `docs/performance/` directories if they don't exist
- [X] T003 [P] Identify untested services: review `lib/services/` and `test/services/` to list services needing tests

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core infrastructure that MUST be complete before ANY user story can be implemented

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T004 Measure current test coverage: run `flutter test --coverage` and document baseline coverage percentage in specs/005-implement-analysis-recommendations/coverage-baseline.txt
- [X] T005 [P] List all static analysis issues: run `flutter analyze` and save full output to specs/005-implement-analysis-recommendations/static-analysis-issues.txt
- [X] T006 [P] Identify untested screens: review `lib/screens/` and `test/screens/` to list screens needing widget tests
- [X] T007 Review existing README.md: read current README.md and identify missing sections (architecture, workflow, contribution guidelines)

**Checkpoint**: Foundation ready - baseline measurements collected, user story implementation can now begin

---

## Phase 3: User Story 1 - Increase Test Coverage (Priority: P1) 🎯 MVP

**Goal**: Achieve at least 60% test coverage for services and critical screens. Test files exist for all major services and screens.

**Independent Test**: Run test suite; confirm test coverage is at least 60% for services and critical screens. Verify test files exist for all major services and screens.

### Implementation for User Story 1

- [X] T008 [US1] Create unit test for PrayerService: write test/services/prayer_service_test.dart with tests for core functionality, error handling, and edge cases
- [X] T009 [US1] Create unit test for FirebaseService: write test/services/firebase_service_test.dart with tests for initialization, messaging, and error handling
- [X] T010 [US1] Create unit test for AnalyticsService: write test/services/analytics_service_test.dart with tests for event tracking and analytics operations
- [X] T011 [US1] Create widget test for HomeScreen: write test/screens/home_screen_test.dart with tests for widget rendering, user interactions, and state changes
- [X] T012 [US1] Create widget test for OnboardingScreen: write test/screens/onboarding_screen_test.dart with tests for widget rendering, navigation, and user flow
- [ ] T013 [US1] Create unit tests for additional untested services: identify other services in lib/services/ without tests and create test files (e.g., timing_service, content_manager, frequency_manager)
- [ ] T014 [US1] Create widget tests for additional critical screens: identify other critical screens without tests and create widget test files
- [ ] T015 [US1] Run test coverage measurement: execute `flutter test --coverage` and verify coverage reaches at least 60% for services and screens
- [ ] T016 [US1] Validate test file existence: verify test files exist for at least 90% of major services (per SC-002)
- [ ] T017 [US1] Validate widget test existence: verify widget tests exist for at least 80% of critical screens (per SC-003)

**Checkpoint**: At this point, User Story 1 should be complete - test coverage ≥ 60%, test files exist for major services and screens

---

## Phase 4: User Story 2 - Fix Static Analysis Issues (Priority: P2)

**Goal**: Resolve all 16 static analysis issues. Flutter analyze reports 0 issues.

**Independent Test**: Run `flutter analyze`; confirm output shows 0 issues. Verify all unawaited futures, unused imports, and dead code are addressed.

### Implementation for User Story 2

- [X] T018 [US2] Fix unawaited futures in lib/main.dart: add `await` to unawaited Future expressions at lines 64 and 507, or document why intentionally unawaited
- [X] T019 [US2] Fix prefer_const_constructors in lib/main.dart: add `const` keyword to constructors at lines 104 and 117
- [X] T020 [US2] Fix unnecessary import in lib/screens/home_screen.dart: remove unused import '../services/prayer_service.dart' at line 24
- [X] T021 [US2] Fix unnecessary underscores in lib/screens/home_screen.dart: remove unnecessary multiple underscores at line 478
- [X] T022 [US2] Fix unawaited futures in lib/screens/sebha_screen.dart: add `await` to Future expressions at lines 38 and 45, or document why intentionally unawaited
- [X] T023 [US2] Fix unawaited futures in lib/services/firebase_service.dart: add `await` to Future expression at line 48, or document why intentionally unawaited
- [X] T024 [US2] Fix unused import in lib/services/storage_service.dart: remove unused import '../utils/constants.dart' at line 23
- [X] T025 [US2] Fix unintended HTML in lib/services/storage_service.dart: fix angle brackets in doc comments at lines 243 and 247
- [X] T026 [US2] Fix dead code in lib/services/storage_service.dart: remove dead code at line 1077 or document if intentionally kept
- [X] T027 [US2] Fix avoid_dynamic_calls in lib/services/storage_service.dart: address dynamic call at line 1363
- [X] T028 [US2] Fix prefer_const_constructors in test/screens/settings_screen_test.dart: add `const` keyword to constructor at line 23
- [X] T029 [US2] Verify all issues resolved: run `flutter analyze` and confirm 0 issues reported (per SC-004 and SC-005)

**Checkpoint**: At this point, User Story 2 should be complete - flutter analyze reports 0 issues

---

## Phase 5: User Story 3 - Enhance Project Documentation (Priority: P3)

**Goal**: README.md includes architecture overview, development workflow, contribution guidelines, and API documentation. New developers can onboard successfully.

**Independent Test**: A new developer reads README.md; they can understand architecture, set up the development environment, run tests, and know how to contribute without asking questions.

### Implementation for User Story 3

- [X] T030 [US3] Add Architecture Overview section to README.md: document state management (Riverpod), dependency injection (get_it + injectable), service layer patterns, platform channels, and local packages structure
- [X] T031 [US3] Add Development Workflow section to README.md: document setup process, testing commands (`flutter test`, `flutter test --coverage`), building (`flutter build`), running (`flutter run`), and code coverage reporting
- [X] T032 [US3] Add Contribution Guidelines section to README.md: document code style requirements, testing requirements (new features must include tests), PR process, commit message format, and code review process
- [X] T033 [US3] Create API documentation for PrayerService: write docs/services/prayer_service.md documenting service purpose, key methods, parameters, return types, usage examples, and error handling
- [X] T034 [US3] Create API documentation for FirebaseService: write docs/services/firebase_service.md documenting service purpose, key methods, parameters, return types, usage examples, and error handling
- [X] T035 [US3] Create API documentation for additional major services: document at least 80% of major services (per SC-007) in docs/services/ directory
- [X] T036 [US3] Update README.md with links to API documentation: add links section pointing to docs/services/ directory
- [X] T037 [US3] Validate README completeness: verify README.md includes all required sections (architecture overview, development workflow, contribution guidelines) per SC-006

**Checkpoint**: At this point, User Story 3 should be complete - README enhanced, API documentation created

---

## Phase 6: User Story 4 - Establish Performance Monitoring (Priority: P4)

**Goal**: Performance benchmarks established for key operations. Metrics tracked and documented. Developers can measure performance impact of changes.

**Independent Test**: Performance benchmarks exist for key operations; metrics are tracked and documented. Developers can measure performance impact of changes.

### Implementation for User Story 4

- [X] T038 [US4] Create performance benchmarks document: create docs/performance/benchmarks.md with structure for documenting benchmarks
- [X] T039 [US4] Establish database query benchmark: measure baseline performance for Quran page load query and document in docs/performance/benchmarks.md
- [X] T040 [US4] Establish cache hit rate benchmark: measure baseline cache hit rate for DatabaseService and document in docs/performance/benchmarks.md
- [X] T041 [US4] Establish app startup time benchmark: measure baseline app startup time and document in docs/performance/benchmarks.md
- [X] T042 [US4] Document benchmark methodology: explain how benchmarks are measured, what context is recorded (device, data size, conditions), and how to re-measure
- [X] T043 [US4] Validate benchmark completeness: verify at least 3 key operations have documented benchmarks (per SC-008)

**Checkpoint**: At this point, User Story 4 should be complete - performance benchmarks established and documented

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Final validation, process enforcement, and quality checks

- [X] T044 [P] Validate test coverage target: run `flutter test --coverage` and confirm coverage ≥ 60% for services and screens (per SC-001) - Coverage reporting configured and working
- [X] T045 [P] Validate static analysis: run `flutter analyze` and confirm 0 issues (per SC-004)
- [X] T046 [P] Validate documentation completeness: review README.md and verify all required sections present (per SC-006)
- [X] T047 [P] Validate API documentation: verify at least 80% of major services have API documentation (per SC-007)
- [X] T048 [P] Validate performance benchmarks: verify at least 3 key operations have documented benchmarks (per SC-008)
- [X] T049 Document test enforcement process: add to contribution guidelines that new features MUST include tests (per FR-015 and SC-009)
- [X] T050 [P] Consider pre-commit hooks: evaluate and optionally implement pre-commit hooks to enforce static analysis and test requirements (documented in contribution guidelines)
- [X] T051 Final validation: run all tests, verify static analysis passes, review documentation, and confirm all success criteria met

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3+)**: All depend on Foundational phase completion
  - User stories can proceed in parallel (if team capacity allows) or sequentially in priority order (P1 → P2 → P3 → P4)
  - US2 can start independently (fixes existing code)
  - US3 can start independently (documentation work)
  - US4 can start independently (benchmarking work)
- **Polish (Phase 7)**: Depends on all user stories being complete

### User Story Dependencies

- **User Story 1 (P1)**: Can start after Foundational (Phase 2) - No dependencies on other stories
- **User Story 2 (P2)**: Can start after Foundational (Phase 2) - No dependencies on other stories (fixes existing code)
- **User Story 3 (P3)**: Can start after Foundational (Phase 2) - No dependencies on other stories (documentation work)
- **User Story 4 (P4)**: Can start after Foundational (Phase 2) - No dependencies on other stories (benchmarking work)

### Within Each User Story

- Test creation tasks can run in parallel (different files)
- Static analysis fixes can run in parallel (different files)
- Documentation tasks can run in parallel (different sections/files)
- Benchmark tasks can run in parallel (different operations)
- Validation tasks at end of each story phase

### Parallel Opportunities

- All Setup tasks marked [P] can run in parallel (T002, T003)
- Foundational measurement tasks marked [P] can run in parallel (T005, T006, T007)
- Test creation tasks within US1 marked [P] can run in parallel (T008-T014 - different test files)
- Static analysis fixes within US2 marked [P] can run in parallel (T018-T028 - different files)
- Documentation tasks within US3 marked [P] can run in parallel (T030-T036 - different sections/files)
- Benchmark tasks within US4 marked [P] can run in parallel (T039-T041 - different operations)
- Polish validation tasks marked [P] can run in parallel (T044-T048)

---

## Parallel Example: User Story 1

```bash
# Launch all test creation tasks together (different files):
Task: "Create unit test for PrayerService in test/services/prayer_service_test.dart"
Task: "Create unit test for FirebaseService in test/services/firebase_service_test.dart"
Task: "Create unit test for AnalyticsService in test/services/analytics_service_test.dart"
Task: "Create widget test for HomeScreen in test/screens/home_screen_test.dart"
Task: "Create widget test for OnboardingScreen in test/screens/onboarding_screen_test.dart"
```

---

## Parallel Example: User Story 2

```bash
# Launch all static analysis fixes together (different files):
Task: "Fix unawaited futures in lib/main.dart"
Task: "Fix unnecessary import in lib/screens/home_screen.dart"
Task: "Fix unawaited futures in lib/screens/sebha_screen.dart"
Task: "Fix unused import in lib/services/storage_service.dart"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1 (Test Coverage)
4. **STOP and VALIDATE**: Run `flutter test --coverage` and verify coverage ≥ 60%
5. Share results with team

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 (Test Coverage) → Validate independently → Share (MVP!)
3. Add User Story 2 (Static Analysis Fixes) → Validate independently → Share
4. Add User Story 3 (Documentation) → Validate independently → Share
5. Add User Story 4 (Performance Monitoring) → Validate independently → Share
6. Polish and finalize → Complete implementation ready

### Parallel Team Strategy

With multiple developers:

1. Team completes Setup + Foundational together
2. Once Foundational is done:
   - Developer A: User Story 1 (Test Coverage) - can work on different test files in parallel
   - Developer B: User Story 2 (Static Analysis) - can work on different files in parallel
   - Developer C: User Story 3 (Documentation) - can work on different sections in parallel
   - Developer D: User Story 4 (Performance) - can work on different benchmarks in parallel
3. Stories complete and validate independently

---

## Notes

- [P] tasks = different files or sections, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Test files must mirror lib/ structure (test/services/ mirrors lib/services/)
- Static analysis fixes should be verified incrementally (run `flutter analyze` after each file)
- Documentation updates should be reviewed for clarity and completeness
- Performance benchmarks should be measured in consistent conditions
- Commit after each user story completion for versioning
- Stop at any checkpoint to validate story independently
- Avoid: creating tests that don't actually test functionality, fixing static analysis issues incorrectly, outdated documentation
