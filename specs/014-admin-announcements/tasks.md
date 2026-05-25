# Tasks: Admin Announcement Notifications (014)

**Input**: Design documents from `/specs/014-admin-announcements/`  
**Prerequisites**: plan.md ✅, spec.md ✅, research.md ✅, data-model.md ✅, contracts/ ✅, quickstart.md ✅

**Tests**: Not requested — no test tasks included.

**Organization**: Tasks grouped by user story for independent implementation and testing.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks in same phase)
- **[Story]**: Which user story this task belongs to (US1/US2/US3)
- Exact file paths included in every task description

---

## Phase 1: Setup

**Purpose**: Create the announcements Cloud Function module structure. No code yet — just the directory and empty files so parallel Phase 2 tasks can target known paths.

- [x] T001 Create `functions/src/announcements/` directory with five empty TypeScript files: `types.ts`, `validator.ts`, `rate-limiter.ts`, `dispatcher.ts`, `index.ts`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core infrastructure that MUST be complete before any user story can be implemented.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [x] T002 [P] Define `AnnouncementDoc` TypeScript interface and `AnnouncementStatus` / `AnnouncementType` enums in `functions/src/announcements/types.ts`. Fields: `type` (`'review_request' | 'event' | 'general'`), `title`, `body`, `deepLink?`, `status?`, `createdAt?`, `processedAt?`, `fcmMessageId?`, `rateLimitExceeded?`, `validationError?`, `error?`
- [x] T003 [P] Create `firestore.rules` at project root with deny-all rule for the `announcements` collection and a default allow for all other paths (**emulator-only** — the open wildcard MUST NOT be deployed to production; see T017 for production verification). Add `"firestore": { "rules": "firestore.rules" }` to `firebase.json`
- [x] T004 Implement `validateAnnouncementDoc(data)` in `functions/src/announcements/validator.ts` — checks `type` is one of the three valid values, `title` and `body` are non-empty strings after trim; returns `{ valid: true }` or `{ valid: false, reason: string }`. Depends on T002
- [x] T005 Implement `checkRateLimit(db: Firestore): Promise<boolean>` in `functions/src/announcements/rate-limiter.ts` — queries `announcements` collection for any document with `status == 'dispatched'` and `createdAt >= now - 24h`; returns `true` if rate limited (block), `false` if safe to proceed. Depends on T002

**Checkpoint**: Foundation ready — user story implementation can now begin.

---

## Phase 3: User Story 1 — Send Announcement to All Users (Priority: P1) 🎯 MVP

**Goal**: Admin writes a Firestore document; all users with notification permissions receive a push notification within 2 minutes.

**Independent Test**: Follow quickstart.md Steps 1–4. Writing a valid document to `announcements/` triggers the Cloud Function and delivers a notification to all subscribed test devices.

### Implementation for User Story 1

- [x] T006 [P] [US1] Implement `sendAnnouncementToTopic(announcement: AnnouncementDoc, docId: string)` in `functions/src/announcements/dispatcher.ts` — builds FCM message with `notification` block (`title`, `body`), `data` block (`type`, `announcementId`, `deepLink` or empty string), `topic: 'announcements'`, `android: { priority: 'high' }`, `apns: { headers: { 'apns-push-type': 'alert', 'apns-priority': '10' } }`; calls `admin.messaging().send(message)`; returns FCM message ID. Depends on T002
- [x] T007 [US1] Implement `sendAnnouncement` Firestore `onDocumentCreated` Cloud Function in `functions/src/announcements/index.ts`. Orchestration order: (1) Read document data; (2) Write `status: 'processing'`, `createdAt: FieldValue.serverTimestamp()`, `triggeredBy: 'admin'` — abort if already set (idempotency guard); (3) Call `validateAnnouncementDoc()` — if invalid write `status: 'rejected', validationError: reason, processedAt` and return; (4) Call `checkRateLimit()` — if limited write `status: 'rejected', rateLimitExceeded: true, processedAt` and return; (5) Call `sendAnnouncementToTopic()` — on success write `status: 'dispatched', fcmMessageId, processedAt`; on error write `status: 'failed', error: message, processedAt`. All status-write calls must include `triggeredBy: 'admin'` (constitution §III auditability). Depends on T004, T005, T006
- [x] T008 [US1] Export `sendAnnouncement` from `functions/src/index.ts` — add `export { sendAnnouncement } from './announcements'`. Note: `functions/src/announcements/index.ts` is the implementation file created in T007; do NOT overwrite it with a barrel. Depends on T007
- [x] T009 [US1] Subscribe to `announcements` FCM topic in `lib/services/firebase_service.dart` — extend `_setupFCMInBackground()` to subscribe to both `health_check` and `announcements` topics using the same retry pattern as `_subscribeToHealthCheckTopicWithRetry()`. Also extend `ensureHealthCheckTopicSubscribed()` to retry both topics. Depends on nothing (Flutter-side, parallel with T006–T008)
- [ ] T010a [US1] Build and deploy Cloud Functions: run `npm --prefix functions run build` then `firebase deploy --only functions` from project root. Confirm deployment succeeds with no TypeScript errors. If the build fails, stop and fix before proceeding to T010b
- [ ] T010b [US1] Run quickstart.md Steps 1–4 on a test device and record results in `specs/014-admin-announcements/checklists/requirements.md`. Depends on T010a

**Checkpoint**: User Story 1 fully functional — admin can broadcast notifications via Firebase Console.

---

## Phase 4: User Story 2 — Categorized Announcement Types (Priority: P2)

**Goal**: Each of the three announcement types (review_request, event, general) is distinguishable to users via notification content and routing.

**Independent Test**: Follow quickstart.md Steps 2–5. Send one document of each `type`; verify notification title/body match what was written, and that `deepLink` tap navigates correctly.

### Implementation for User Story 2

- [x] T011 [P] [US2] Add Android notification channel hints to `functions/src/announcements/dispatcher.ts` — extend the FCM message `android` block with `notification: { channelId: type }` so Android routes review_request / event / general notifications to distinct channels if the app has them registered. Depends on T006
- [x] T012 [P] [US2] Handle `type` and `deepLink` fields in foreground FCM message handler in `lib/services/firebase_service.dart` — in the `FirebaseMessaging.onMessage.listen` handler, log the announcement type and `data['deepLink']` for foreground messages (no navigation needed, OS does not auto-display; log for debugging)
- [x] T013 [US2] Implement deep link routing in `lib/main.dart` — in `FirebaseMessaging.instance.getInitialMessage()` and `FirebaseMessaging.onMessageOpenedApp.listen()` handlers, read `message.data['deepLink']`; if non-empty, attempt to open the URL using the existing navigation/MethodChannel infrastructure; if empty or absent, navigate to home screen. Depends on T009

**Checkpoint**: User Stories 1 and 2 both functional — types are distinguishable and deep links route correctly.

---

## Phase 5: User Story 3 — Delivery Confirmation for Admin (Priority: P3)

**Goal**: Every broadcast attempt produces a clear, queryable record in Firestore. Admin can inspect the `announcements` collection to confirm delivery or diagnose failures.

**Independent Test**: Follow quickstart.md Steps 3, 6, and 7. Verify that after each trigger (success, rate-limited, invalid input), the Firestore document `status`, `fcmMessageId`, and `processedAt` fields are correctly written.

### Implementation for User Story 3

- [x] T014 [P] [US3] Add structured `console.log` and `console.error` statements at every outcome path in `functions/src/announcements/index.ts`: (a) processing start with `docId`; (b) idempotency skip with existing status; (c) validation failure with `validationError`; (d) rate limit rejection; (e) FCM dispatch success with `fcmMessageId`; (f) FCM dispatch failure with error message. Log format: `[announcements] <event> <docId> <details>`. Depends on T007
- [x] T015 [P] [US3] Verify all Firestore status-write calls in `functions/src/announcements/index.ts` use a single `update()` call per outcome path (not multiple separate writes) to ensure atomicity. Each update must include `processedAt: FieldValue.serverTimestamp()`. Depends on T007
- [ ] T016 [US3] Run quickstart.md Steps 5–7 (deep link tap, rate limit rejection, validation rejection); mark each acceptance checklist item as passed or note failures in `specs/014-admin-announcements/checklists/requirements.md`. Re-deploy if any failures require code changes. Depends on T013, T014, T015

**Checkpoint**: All three user stories functional. Admin has full delivery visibility via Firestore document status fields.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final hardening, deployment, and documentation.

- [ ] T017 [P] Deploy Firestore Security Rules: `firebase deploy --only firestore:rules` from project root. **Before deploying, verify production rules do NOT include the `allow read, write: if true` open wildcard** (emulator-only, see T003). Confirm `announcements` collection rejects client SDK writes (test via Firebase Console REST explorer or emulator)
- [ ] T018 Run full quickstart.md acceptance checklist (all 10 items) and confirm all pass; update `specs/014-admin-announcements/checklists/requirements.md` with final results
- [x] T019 [P] Update `CLAUDE.md` Active Technologies section to add feature `014-admin-announcements` entry: Firestore-triggered Cloud Functions for broadcast push notifications via FCM topics

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies — start immediately
- **Phase 2 (Foundational)**: Depends on Phase 1 — BLOCKS all user stories
- **Phase 3 (US1)**: Depends on Phase 2 — Flutter task T009 can run in parallel with T006–T008
- **Phase 4 (US2)**: Depends on Phase 3 — T011 and T012 can run in parallel
- **Phase 5 (US3)**: Depends on Phase 3 — T014 and T015 can run in parallel
- **Phase 6 (Polish)**: Depends on all user story phases complete

### User Story Dependencies

- **US1 (P1)**: Can start after Phase 2 — no dependency on US2 or US3
- **US2 (P2)**: Can start after US1 dispatcher exists (T006) — T011 and T012 are parallel
- **US3 (P3)**: Can start after US1 function exists (T007) — T014 and T015 are parallel

### Within Each Story

- Types → Validator & Rate-limiter → Dispatcher → Function → Export
- Flutter subscription (T009) is independent of all function tasks
- Deep link (T013) depends on Flutter subscription (T009)
- Logging (T014) and atomicity (T015) depend on the function existing (T007)

### Parallel Opportunities

```bash
# Phase 2 — run all together:
T002  # types.ts
T003  # firestore.rules + firebase.json update

# Phase 3 — Flutter side is independent:
T006  # dispatcher.ts (parallel — only depends on T002)
T007  # announcements/index.ts (after T004, T005, T006)
T009  # firebase_service.dart (parallel with T006–T008)

# Phase 4 — two parallel Flutter/Functions tasks:
T011  # dispatcher.ts android channel update
T012  # firebase_service.dart foreground handler

# Phase 5 — two parallel function hardening tasks:
T014  # structured logging
T015  # atomic writes verification

# Phase 6 — parallel cleanup:
T017  # deploy firestore rules (verify no open wildcard)
T019  # CLAUDE.md update
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (T001)
2. Complete Phase 2: Foundational (T002–T005)
3. Complete Phase 3: User Story 1 (T006–T010b)
4. **STOP and VALIDATE**: Run quickstart.md Steps 1–4 on a test device (T010b)
5. Deploy to production if passing

### Incremental Delivery

1. Setup + Foundational → Function module scaffolded
2. US1 complete → Admin can send basic broadcasts (**MVP shipped**)
3. US2 complete → Type differentiation + deep links work
4. US3 complete → Admin has full delivery visibility
5. Polish → Rules deployed, checklist signed off

---

## Notes

- [P] tasks = different files, no blocking dependencies on incomplete tasks in same phase
- [Story] label maps task to user story for traceability
- Each user story is independently completable and testable
- Commit after each phase checkpoint
- T010 and T016 are verification tasks — re-run deploy if they surface failures
- Avoid modifying `functions/src/revive/` — existing revive module is unrelated and must not be disturbed
