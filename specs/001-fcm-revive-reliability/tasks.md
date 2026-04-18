# Tasks: FCM Revive Reliability

**Input**: Design documents from `D:/hisn/specs/001-fcm-revive-reliability/`
**Prerequisites**: `plan.md` (required), `spec.md` (required), `research.md`, `data-model.md`, `contracts/revive-api.openapi.yaml`, `quickstart.md`

**Tests**: No explicit TDD/test-first requirement was requested in the feature spec, so this task list focuses on implementation and executable validation flows in `specs/001-fcm-revive-reliability/quickstart.md`.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)
- Every task includes a concrete file path

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Initialize revive module structure and configuration surfaces.

- [X] T001 Create revive module folder structure in `functions/src/revive/` (create `config.ts`, `types.ts`, `index.ts` stubs)
- [X] T002 Add revive environment/config loading hooks in `functions/src/revive/config.ts`
- [X] T003 [P] Add revive function export placeholders in `functions/src/index.ts`
- [X] T004 [P] Add revive operational documentation stub in `docs/fcm-revive-reliability.md`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core primitives required by all user stories.

**CRITICAL**: No user story work should start before this phase is complete.

- [X] T005 Implement shared domain entities (`RecoveryIncident`, `NotificationDeliveryRecord`, `DeliveryAttempt`, `ReplayJob`, `RecipientEndpoint`) in `functions/src/revive/types.ts`
- [X] T006 Implement Firestore repository layer for revive entities in `functions/src/revive/repositories.ts`
- [X] T007 Implement idempotency key and duplicate suppression helpers in `functions/src/revive/deduplication.ts`
- [X] T008 [P] Implement recipient endpoint resolver (latest active revision lookup) in `functions/src/revive/endpoint-resolver.ts`
- [X] T009 [P] Implement structured metrics/logging utilities for revive KPIs in `functions/src/revive/metrics.ts`
- [X] T010 Implement support-operator authorization middleware in `functions/src/revive/http-auth.ts`
- [X] T011 Implement shared audit writer utilities in `functions/src/revive/audit-log.ts`

**Checkpoint**: Foundation complete; user stories can proceed.

---

## Phase 3: User Story 1 - Automatic Recovery of Failed Delivery (Priority: P1)

**Goal**: Automatically detect interruptions and recover eligible notification delivery within defined timing/validity constraints.

**Independent Test**: Simulate temporary delivery disruption and verify recovery activates within 1 minute, retries execute with policy, and valid notifications are eventually delivered or finalized with reason.

### Implementation for User Story 1

- [X] T012 [US1] Implement revive signal ingestion (`provider_outage`, `app_failure_threshold`) in `functions/src/revive/signal-ingest.ts`
- [X] T013 [US1] Implement sustained-window activation logic (30 consecutive seconds) in `functions/src/revive/incident-lifecycle.ts`
- [X] T014 [US1] Implement app-level trigger threshold logic (3 consecutive failures in 5 minutes) in `functions/src/revive/incident-lifecycle.ts`
- [X] T015 [US1] Implement retry engine with fixed policy cadence (15s, 60s, 180s, 600s, then every 15m; max 24 attempts) and expiry enforcement in `functions/src/revive/retry-engine.ts`
- [X] T016 [US1] Implement backlog recovery worker for post-outage queue clearing in `functions/src/revive/backlog-recovery.ts`
- [X] T017 [P] [US1] Emit app failure signals from Android health analytics in `android/app/src/main/kotlin/com/ahmed/hisn/ServiceHealthAnalytics.kt`
- [X] T018 [P] [US1] Emit app failure signals from iOS health-check handling in `ios/Runner/AppDelegate.swift`
- [X] T019 [P] [US1] Ensure health_check subscription and revive signal forwarding hooks in `lib/services/firebase_service.dart`
- [X] T020 [US1] Wire `/v1/revive/signals` endpoint handler into function exports in `functions/src/index.ts`
- [X] T021 [US1] Persist per-attempt and terminal outcomes for auditability in `functions/src/revive/audit-log.ts`

**Checkpoint**: US1 provides automatic interruption detection and recovery end-to-end.

---

## Phase 4: User Story 2 - Redundant Delivery Continuity (Priority: P2)

**Goal**: Maintain delivery continuity when one route is unavailable while preventing recipient-visible duplicates.

**Independent Test**: Force primary route failure and verify backup route delivery occurs within validity window, with strict dedupe ensuring at most one visible delivery.

### Implementation for User Story 2

- [X] T022 [US2] Implement revive eligibility-by-category policy (critical always included) in `functions/src/revive/eligibility-policy.ts`
- [X] T023 [US2] Implement primary/backup route selection policy in `functions/src/revive/failover-routing.ts`
- [X] T024 [US2] Implement delivery dispatcher that retries then fails over by policy in `functions/src/revive/delivery-dispatcher.ts`
- [X] T025 [US2] Integrate strict dedupe checks across retry/failover paths in `functions/src/revive/delivery-dispatcher.ts`
- [X] T026 [P] [US2] Add route-aware success/failure/duplicate-suppression metrics in `functions/src/revive/metrics.ts`
- [X] T027 [P] [US2] Add route/source diagnostic fields in Android FCM handler logs in `android/app/src/main/kotlin/com/ahmed/hisn/FCMService.kt`
- [X] T028 [US2] Connect failover dispatcher to retry engine execution flow in `functions/src/revive/retry-engine.ts`

**Checkpoint**: US2 delivers resilient routing with strict duplicate prevention.

---

## Phase 5: User Story 3 - Operational Control for Unrecovered Failures (Priority: P3)

**Goal**: Provide support operators visibility and safe replay controls for unresolved failures.

**Independent Test**: Create unresolved failures, verify operator status views expose reasons/recipients, then trigger replay and confirm only eligible non-delivered recipients are processed.

### Implementation for User Story 3

- [X] T029 [US3] Implement incident summary API for `GET /v1/revive/incidents/{incidentId}` with explicit `400/401/403/404` outcomes in `functions/src/revive/http-incidents.ts`
- [X] T030 [US3] Implement incident delivery listing API for `GET /v1/revive/incidents/{incidentId}/deliveries` with explicit `400/401/403/404` outcomes in `functions/src/revive/http-deliveries.ts`
- [X] T031 [US3] Extend operational API contract for explicit auth/invalid responses and support `selection.recipientIds` in `specs/001-fcm-revive-reliability/contracts/revive-api.openapi.yaml`
- [X] T032 [US3] Implement replay creation API for `POST /v1/revive/replays` with authorization, max 5000 cap, and single-recipient selection support in `functions/src/revive/http-replays.ts`
- [X] T033 [US3] Implement replay status API for `GET /v1/revive/replays/{replayJobId}` with explicit `400/401/403/404` outcomes in `functions/src/revive/http-replays.ts`
- [X] T034 [US3] Implement replay orchestrator (skip delivered/expired, process valid failed/recovering, and honor specific recipient selection) in `functions/src/revive/replay-service.ts`
- [X] T035 [P] [US3] Implement operator status query service (delivered/recovering/failed/expired filters) in `functions/src/revive/status-query.ts`
- [X] T036 [US3] Wire US3 revive APIs into exported functions in `functions/src/index.ts`
- [X] T037 [US3] Record replay operator/audit fields (`requested_by`, filters, recipientIds, counts, timestamps) in `functions/src/revive/audit-log.ts`

**Checkpoint**: US3 provides safe operator observability and replay controls.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final alignment, operational hardening, and execution validation.

- [X] T038 [P] Align contract examples and constraints with implemented handlers in `specs/001-fcm-revive-reliability/contracts/revive-api.openapi.yaml`
- [X] T039 [P] Update execution and verification flow (including single-recipient replay and iOS signal checks) in `specs/001-fcm-revive-reliability/quickstart.md`
- [X] T040 Implement monthly SLO aggregation job for SC-001, SC-002, SC-003, SC-004, SC-005, and SC-006 in `functions/src/revive/slo-aggregation.ts`
- [X] T041 Wire monthly SLO aggregation trigger/export and SC-003/SC-005 latency compliance outputs in `functions/src/index.ts`
- [X] T042 Document alert thresholds, SLO formulas, SC-003/SC-005 latency measurements, and reporting cadence in `docs/fcm-revive-reliability.md`
- [X] T043 Run end-to-end quickstart validation and append observed outcomes in `specs/001-fcm-revive-reliability/research.md`
- [X] T044 Capture and persist support status-view timestamp events required by FR-014 in `functions/src/revive/status-query.ts` and `functions/src/revive/audit-log.ts`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: Starts immediately.
- **Phase 2 (Foundational)**: Depends on Phase 1 and blocks all user stories.
- **Phase 3 (US1)**: Depends on Phase 2.
- **Phase 4 (US2)**: Depends on Phase 2; can run after or alongside US1 if capacity allows.
- **Phase 5 (US3)**: Depends on Phase 2; can run after or alongside US1/US2 if capacity allows.
- **Phase 6 (Polish)**: Depends on completion of desired user stories.

### User Story Dependency Graph

- **MVP path**: US1
- **Incremental expansion**: US1 -> US2 -> US3 (priority order)
- **Parallel-capable path after foundation**: US1 || US2 || US3

### Within Each User Story

- Policy/contract alignment before endpoint wiring
- Core orchestration/service logic before export/wiring tasks
- Story checkpoint must pass independent test criteria before moving on

---

## Parallel Execution Examples

### User Story 1

```text
Run in parallel:
- T017 in android/app/src/main/kotlin/com/ahmed/hisn/ServiceHealthAnalytics.kt
- T018 in ios/Runner/AppDelegate.swift
- T019 in lib/services/firebase_service.dart

Then continue with:
- T020 in functions/src/index.ts after T012-T016
```

### User Story 2

```text
Run in parallel:
- T026 in functions/src/revive/metrics.ts
- T027 in android/app/src/main/kotlin/com/ahmed/hisn/FCMService.kt

Then continue with:
- T028 in functions/src/revive/retry-engine.ts after T023-T025
```

### User Story 3

```text
Run in parallel:
- T029 in functions/src/revive/http-incidents.ts
- T030 in functions/src/revive/http-deliveries.ts
- T031 in specs/001-fcm-revive-reliability/contracts/revive-api.openapi.yaml
- T035 in functions/src/revive/status-query.ts

Then continue with:
- T036 in functions/src/index.ts after T029-T034
```

---

## Implementation Strategy

### MVP First (US1 only)

1. Complete Phase 1 and Phase 2
2. Complete Phase 3 (US1)
3. Validate US1 using its independent test criteria and quickstart checks
4. Stop for stakeholder validation before expanding scope

### Incremental Delivery

1. Deliver US1 (automatic recovery)
2. Deliver US2 (route redundancy)
3. Deliver US3 (operator replay/status)
4. Run Phase 6 polish and full quickstart validation

### Parallel Team Strategy

1. Team completes Setup + Foundational together
2. After Phase 2, assign separate owners:
   - Engineer A: US1 orchestration and platform signal parity
   - Engineer B: US2 failover routing
   - Engineer C: US3 operator APIs and replay controls
3. Merge per-story checkpoints independently, then run cross-cutting polish

---

## Notes

- All tasks follow the required checklist format: `- [ ] T### [P?] [US?] Description with file path`.
- `[P]` tasks target separate files to reduce merge conflicts.
- Story labels are applied only to user story phases.
- This plan keeps US1 as the recommended MVP scope.
