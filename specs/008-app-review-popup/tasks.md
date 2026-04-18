# Tasks: In-App Store Review Prompt

**Input**: Design documents from `specs/008-app-review-popup/`  
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: Not requested in the feature specification; no test tasks included.

**Organization**: Tasks grouped by user story so each story can be implemented and validated independently.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: User story (US1, US2)
- Include exact file paths in descriptions

## Path Conventions

- **Mobile (this project)**: `lib/` at repository root (Flutter)

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Add dependency required for opening the store.

- [x] T001 Add in_app_review dependency in pubspec.yaml

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Persistence and open-count logic that both user stories depend on. No user story work can begin until this phase is complete.

- [x] T002 Add storage keys and get/set methods for review main-app open count and prompt state in lib/services/storage_service.dart per specs/008-app-review-popup/contracts/review-prompt-state.yaml
- [x] T003 Implement eligibility check (shouldShowReviewPrompt: never_prompted && count==4, or dismissed && count==last_dismissed_at_count+4) in lib/services/storage_service.dart or lib/services/review_prompt_service.dart
- [x] T004 Increment main-app open count on cold start in lib/main.dart (non-overlay branch, after StorageService.init(), before runApp)
- [x] T005 Increment main-app open count on app resume in lib/main.dart (WidgetsBindingObserver in HesnAppLoader or main-app root widget)

**Checkpoint**: Foundation ready — user story implementation can begin

---

## Phase 3: User Story 1 — First-Time Review Prompt (Priority: P1) — MVP

**Goal**: User sees a localized review-request popup on the 4th main-app open, after the main screen is visible with a short delay; can accept (go to store) or dismiss.

**Independent Test**: Open the app four times (main app only). On the 4th open, after home is visible and a short delay, the review prompt appears. User can tap Review (opens store) or Dismiss.

### Implementation for User Story 1

- [x] T006 [P] [US1] Add l10n strings for review dialog (title, message, rate button, later/dismiss button) in lib/l10n/app_en.arb and lib/l10n/app_ar.arb
- [x] T007 [US1] Create review request dialog widget with localized title, message, and two actions (Review, Dismiss) in lib/widgets/review_request_dialog.dart
- [x] T008 [US1] After main screen (home) is visible with 1–2 s delay, check eligibility and show review dialog in lib/screens/home_screen.dart
- [x] T009 [US1] Wire Review button to in_app_review openStoreListing() and set prompt state to accepted on success in lib/widgets/review_request_dialog.dart (Android: use applicationId from android/app/build.gradle.kts; iOS: use numeric App Store ID from App Store Connect — see plan.md “Store listing IDs”)
- [x] T010 [US1] Wire Dismiss button to set prompt state to dismissed and last_dismissed_at_count to current open count in lib/widgets/review_request_dialog.dart

**Checkpoint**: User Story 1 is functional — 4th open shows prompt; accept opens store and stops future prompts; dismiss closes dialog.

---

## Phase 4: User Story 2 — Re-Prompt After Dismissal Every Four Openings (Priority: P1)

**Goal**: After user dismisses the prompt, it appears again only after every four more main-app opens (e.g. 8th, 12th, 16th). If user taps Review but the store fails to open, treat as dismissed.

**Independent Test**: Dismiss on 4th open; open app 5th, 6th, 7th times — no prompt. On 8th open, prompt appears. Tap Review; if store fails to open, prompt appears again after four more opens.

### Implementation for User Story 2

- [x] T011 [US2] On Review tap, if openStoreListing() throws or fails, treat as dismissed (do not set accepted; set dismissed and last_dismissed_at_count) in lib/widgets/review_request_dialog.dart

**Checkpoint**: User Stories 1 and 2 both work; re-prompt every 4 opens after dismiss; store failure = dismissed.

---

## Phase 5: Polish & Cross-Cutting Concerns

**Purpose**: Validation and generated assets.

- [ ] T012 Run quickstart.md validation (manual per specs/008-app-review-popup/quickstart.md: reset state, trigger 4th open, dismiss, trigger 8th open, accept)
- [x] T013 Regenerate l10n if not already run on build: run flutter gen-l10n from repo root to update lib/l10n/generated/ from lib/l10n/app_*.arb (skip if your build already runs gen-l10n)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies — start immediately
- **Phase 2 (Foundational)**: Depends on Phase 1 — BLOCKS all user stories
- **Phase 3 (US1)**: Depends on Phase 2
- **Phase 4 (US2)**: Depends on Phase 3 (same dialog and storage)
- **Phase 5 (Polish)**: Depends on Phase 4

### User Story Dependencies

- **User Story 1 (P1)**: Starts after Phase 2. Delivers first-time prompt on 4th open and accept/dismiss actions.
- **User Story 2 (P1)**: Builds on US1; adds re-prompt logic (eligibility in T003) and store-failure handling (T011).

### Within Each Phase

- Phase 2: T002 before T003 (storage before eligibility); T002 before T004/T005 (storage before increment).
- Phase 3: T006 can run in parallel with T007; T007 before T008/T009/T010 (dialog before wiring).

### Parallel Opportunities

- T006 [P] can run alongside start of T007 (l10n vs dialog widget).
- After T002, T004 and T005 can be done in either order (different call sites).

---

## Parallel Example: User Story 1

```text
# L10n and dialog widget in parallel:
T006: Add l10n strings in lib/l10n/app_en.arb and lib/l10n/app_ar.arb
T007: Create lib/widgets/review_request_dialog.dart
# Then wire in home and dialog:
T008, T009, T010 (sequential: show in home, then Review/Dismiss actions)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (T001)
2. Complete Phase 2: Foundational (T002–T005)
3. Complete Phase 3: User Story 1 (T006–T010)
4. **STOP and VALIDATE**: Open app 4 times, see prompt; accept or dismiss
5. Demo/ship if ready

### Incremental Delivery

1. Setup + Foundational → persistence and open count working
2. Add US1 → 4th open shows prompt; accept/dismiss (MVP)
3. Add US2 → re-prompt every 4 after dismiss; store failure = dismissed
4. Polish → quickstart validation, l10n

### Task Count Summary

| Phase            | Tasks   | Count |
|------------------|---------|-------|
| Phase 1 Setup    | T001    | 1     |
| Phase 2 Foundational | T002–T005 | 4  |
| Phase 3 US1      | T006–T010 | 5  |
| Phase 4 US2      | T011    | 1     |
| Phase 5 Polish   | T012–T013 | 2  |
| **Total**        |         | **13** |

---

## Notes

- [P] tasks use different files and have no ordering dependency with each other.
- [US1]/[US2] map tasks to user stories for traceability.
- Each user story is independently testable per Independent Test above.
- Commit after each task or logical group.
- Overlay launches must not increment count (only main-app path in main.dart).
