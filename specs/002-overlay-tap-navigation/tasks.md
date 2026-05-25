# Tasks: Overlay and Notification Tap-to-Content Navigation

**Input**: Design documents from `/specs/002-overlay-tap-navigation/`
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Organization**: Tasks grouped by user story (US1 Overlay tap, US2 Notification tap) to enable independent implementation and testing.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2)
- Include exact file paths in descriptions

## Path Conventions

- **Flutter**: `lib/`, `packages/quran_library/`
- **Android**: `android/app/src/main/kotlin/com/ahmed/hisn/`
- **iOS**: `ios/Runner/`
- **Tests**: `test/`

---

## Phase 1: Setup (Verification)

**Purpose**: Verify 001-core-flow structure exists; no new dependencies

- [X] T001 Verify project structure (lib/, android/, ios/) and OverlayNavigationHandler exists in lib/services/overlay_navigation_handler.dart
- [X] T002 Verify intervention_overlay_screen.dart, OverlayService.kt, HesnMonitorService.kt, MainActivity.kt, NotificationManager.swift exist per plan.md

---

## Phase 2: Foundational (Invalid Content Fallback)

**Purpose**: OverlayNavigationHandler must navigate to home when content is unavailable; blocks both US1 and US2

**⚠️ CRITICAL**: Both overlay tap and notification tap flow through OverlayNavigationHandler; fallback ensures FR-005 and SC-004.

- [X] T003 Add fallback to home screen in OverlayNavigationHandler when content lookup fails or is invalid in lib/services/overlay_navigation_handler.dart (catch errors in _navigateToQuran and _navigateToAdhkar; call navigator.popUntil or pushReplacement with HomeScreen; no crash, no SnackBar)

**Checkpoint**: Invalid content no longer causes crash; user lands on home

---

## Phase 3: User Story 1 – Tap on Overlay Opens App at Same Content (Priority: P1) 🎯 MVP

**Goal**: User taps on overlay content (Arabic, reference, transliteration) and app opens/navigates to that content (Quran reader or Adhkar detail screen).

**Independent Test**: Trigger overlay with Quran or Adhkar content, tap on the content/text body. App opens and shows Quran reader at that chunk or Adhkar detail screen. Works from background/not running.

- [X] T004 [P] [US1] Wrap content area (Arabic, transliteration, reference) in GestureDetector calling _handleNavigateToSource when content.hasNavigationData in lib/screens/intervention_overlay_screen.dart; exclude padding, decorative areas, and buttons from tap target
- [X] T005 [P] [US1] Verify Android native overlay cardContainer tap target covers content body only (Arabic, reference, transliteration) and calls navigateToContent() in android/app/src/main/kotlin/com/ahmed/hisn/OverlayService.kt; adjust view hierarchy if needed to match spec

**Checkpoint**: Overlay content tap navigates to correct content on both Flutter overlay (if shown) and Android native overlay

---

## Phase 4: User Story 2 – Tap on Notification Opens App at Same Content (Priority: P2)

**Goal**: User taps content notification and app opens/navigates to that content (Quran reader or Adhkar detail screen).

**Independent Test**: Trigger content notification (Quran or Adhkar), tap the notification. App opens and shows Quran reader at that chunk or Adhkar detail screen. Works from any app state.

- [X] T006 [US2] Put content extras (contentType, surahId, ayahNum for Quran; contentType, adhkarId, categoryName for Adhkar) in openIntent when creating content notification in android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt
- [X] T007 [US2] Put content extras in openIntent when MainActivity.showContentNotificationFromFlutter creates the notification in android/app/src/main/kotlin/com/ahmed/hisn/MainActivity.kt
- [X] T008 [US2] In MainActivity.handleIntent when action is ACTION_CONTENT_NOTIFICATION_TAPPED, extract intent extras and pass them to contentNotificationMethodChannel.invokeMethod("contentNotificationDismissed", args) instead of null in android/app/src/main/kotlin/com/ahmed/hisn/MainActivity.kt
- [X] T009 [P] [US2] Verify iOS NotificationManager passes userInfo to contentNotificationChannel.invokeMethod("contentNotificationDismissed", userInfo) when user taps content reminder in ios/Runner/NotificationManager.swift; fix if userInfo is not passed

**Checkpoint**: Notification tap on Android and iOS navigates to correct content

---

## Phase 5: Polish & Cross-Cutting Concerns

**Purpose**: Validation and consistency

- [X] T010 [P] Run quickstart.md validation: flutter run, verify overlay content tap and notification tap flows per specs/002-overlay-tap-navigation/quickstart.md

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies
- **Phase 2 (Foundational)**: Depends on Phase 1
- **Phase 3 (US1)**: Depends on Phase 2
- **Phase 4 (US2)**: Depends on Phase 2 (can run in parallel with US1)
- **Phase 5 (Polish)**: Depends on Phase 3 and Phase 4

### User Story Dependencies

- **US1 (Overlay tap)**: Depends on Phase 2 – no US2 dependency
- **US2 (Notification tap)**: Depends on Phase 2 – no US1 dependency
- US1 and US2 can be implemented in parallel after Phase 2

### Parallel Opportunities

- T004 (Flutter overlay) and T005 (Android overlay) within US1 – different files
- T006, T007, T008 (Android notification) can run sequentially (same MainActivity/HesnMonitorService)
- T009 (iOS) can run in parallel with T006–T008

---

## Implementation Strategy

### MVP First (Phase 3 – US1)

1. Phase 1: Setup verification
2. Phase 2: Foundational (invalid content fallback)
3. Phase 3: US1 – Overlay tap
4. **STOP and VALIDATE**: Test overlay content tap on Android
5. Demo overlay tap → navigation flow

### Incremental Delivery

1. Setup + Foundational → Safe fallback in place
2. US1 → Overlay tap works
3. US2 → Notification tap works
4. Polish → Quickstart validation

### Suggested MVP Scope

**Phases 1–3** (T001–T005): Setup + Foundational + Overlay tap (US1)

---

## Notes

- [P] tasks = different files, no cross-task dependencies
- [Story] label maps task to flow for traceability
- No test tasks – spec does not request TDD; manual validation via quickstart.md
- All paths relative to repo root
