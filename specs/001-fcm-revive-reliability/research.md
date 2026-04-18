# Phase 0 Research: FCM Revive Reliability

## Decision 1: Revive trigger policy

- Decision: Enter revive mode when either provider outage signal or app-level failure threshold is met for a sustained 30-second window.
- Rationale: This keeps recovery sensitive to real outages while preventing mode flapping from short signal spikes.
- Alternatives considered:
  - Provider-only trigger: rejected because app-observed failures can occur before provider status updates.
  - App-only trigger: rejected because provider outage signals are a strong early indicator.
  - Require both signals: rejected because detection latency increases during partial outages.

## Decision 2: App-level failure threshold

- Decision: Treat 3 consecutive delivery/health failures within 5 minutes as an app-level revive trigger signal.
- Rationale: This balances fast detection with false-positive resistance and aligns with the clarified "short sustained window" behavior.
- Alternatives considered:
  - Single failure trigger: rejected due to noisy transient conditions.
  - 5+ failures trigger: rejected because recovery would start too late.

## Decision 3: Retry and expiration policy

- Decision: Use bounded exponential backoff (15s, 60s, 180s, 600s, then every 15m) until delivered, retry budget exhausted, or notification validity expires.
- Rationale: Fast initial retries recover transient faults quickly; longer intervals reduce pressure during outages.
- Alternatives considered:
  - Fixed interval retries: rejected as either too slow initially or too expensive at scale.
  - Unlimited retries: rejected because it violates expiry expectations and operational control.

## Decision 4: Deduplication model

- Decision: Use an idempotency key per recipient-delivery target (`notification_id + recipient_id + channel + revision`) across retry, failover, and replay actions.
- Rationale: Enforces strict duplicate prevention while allowing retries on unresolved attempts.
- Alternatives considered:
  - Time-window dedupe only: rejected because collisions can leak duplicates after window rollover.
  - Delivery-attempt index only: rejected because replay and failover can bypass index continuity.

## Decision 5: Audit and operator visibility storage

- Decision: Persist `RecoveryIncident`, `NotificationDeliveryRecord`, `DeliveryAttempt`, and `ReplayJob` entities in Firestore with 30-day retention and emit structured logs for operational telemetry.
- Rationale: Firestore supports queryable support views and replay targeting; logs support alerting and long-term investigation.
- Alternatives considered:
  - Logs only: rejected because operator replay/status workflows need queryable record state.
  - Device-local storage only: rejected because support operators need centralized cross-device visibility.

## Decision 6: Replay safety guardrails

- Decision: Restrict replay to authorized support operators, valid/non-expired records, and recipients not already delivered; cap one replay job to 5,000 recipients.
- Rationale: Prevents duplicate user impact and controls operational blast radius.
- Alternatives considered:
  - No replay cap: rejected due to failure-domain risk during large incidents.
  - Manual per-recipient replay only: rejected because incident response would be too slow.

## Decision 7: Reliability observability package

- Decision: Track metrics for trigger latency, recovery queue depth, retry success rate, duplicate suppression count, replay success rate, and backlog-clear time.
- Rationale: These signals directly validate SC-001 through SC-006 and support incident triage.
- Alternatives considered:
  - Success/failure counters only: rejected because they do not reveal trigger lag or backlog recovery health.

## Research completion

All initial technical unknowns are resolved and no open clarification markers remain for planning.

## Implementation validation snapshot (2026-02-23)

- `functions` TypeScript compile check completed successfully:
  - Command: `npm --prefix D:/hisn/functions run build`
  - Result: pass (`tsc` succeeded)
- Contract and quickstart alignment updates completed for:
  - `reviveApi` server base path
  - `selection.recipientIds` and `statusViewedAt` replay inputs
  - status-view filter query params (`categories`, `onlyUnexpired`)

## Quickstart execution attempt (2026-02-23, sandbox)

- Attempted command:
  - `firebase.cmd emulators:exec --only functions --project hisn-5b20c ...`
- Observed blocker:
  - Functions emulator fails to load function definitions with `Failed to load function definition from source: Error: spawn EPERM`.
  - Firestore emulator path also requires Java child-process execution and writable Firebase CLI config location.
- Outcome:
  - End-to-end HTTP quickstart checks could not be executed fully in this sandbox.
  - T043 remains open pending execution in a non-restricted environment.
- Prepared for immediate manual execution:
  - Validation script: `specs/001-fcm-revive-reliability/validate-quickstart.mjs`
  - Emulator config: `specs/001-fcm-revive-reliability/firebase.emulator.validation.json`
  - Emulator rules/indexes:
    - `specs/001-fcm-revive-reliability/firestore.emulator.rules`
    - `specs/001-fcm-revive-reliability/firestore.emulator.indexes.json`

## End-to-end quickstart validation (2026-02-23, outside sandbox)

- Command executed:
  - `firebase.cmd emulators:exec --config .\specs\001-fcm-revive-reliability\firebase.emulator.validation.json --only functions,firestore --project hisn-5b20c "node .\specs\001-fcm-revive-reliability\validate-quickstart.mjs"`
- Result:
  - Script exited successfully (`code 0`).
  - Functions loaded and `reviveApi` endpoint served successfully.
- Verified response checks from validation output:
  - Signal ingest:
    - `POST /v1/revive/signals` -> `202`
  - Auth boundary:
    - Unauthenticated `GET /v1/revive/incidents/{incidentId}` -> `401`
  - Incident read:
    - Authenticated `GET /v1/revive/incidents/{incidentId}` -> `200`
  - Deliveries read:
    - Authenticated `GET /v1/revive/incidents/{incidentId}/deliveries` -> `200`
  - Replay create:
    - `POST /v1/revive/replays` -> `202`
  - Replay status:
    - `GET /v1/revive/replays/{replayJobId}` -> `200`
  - Single-recipient replay create:
    - `POST /v1/revive/replays` with `selection.recipientIds` -> `202`

- Runtime issues fixed during validation:
  - Replaced invalid timestamp construction path with Firestore `Timestamp` usage from `firebase-admin/firestore`.
  - Enabled `ignoreUndefinedProperties` in Firestore settings to prevent runtime write failures on optional fields.

- Validation conclusion:
  - End-to-end quickstart path is now executable and passing in emulator environment.
