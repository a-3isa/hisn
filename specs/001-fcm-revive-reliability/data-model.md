# Data Model: FCM Revive Reliability

## Entity: RecoveryIncident

Purpose: Represents a detected outage or degradation window that triggers revive mode.

Fields:
- `incident_id` (string, required, unique)
- `status` (enum: `detecting`, `active`, `stabilizing`, `resolved`, required)
- `trigger_sources` (set enum: `provider_outage`, `app_failure_threshold`, required)
- `started_at` (timestamp, required)
- `resolved_at` (timestamp, optional)
- `sustained_window_seconds` (integer, required, default `30`)
- `impact_scope` (object, required): notification categories, estimated recipients
- `notes` (string, optional)

Validation rules:
- `resolved_at` must be greater than `started_at` when present.
- `trigger_sources` must contain at least one source.

State transitions:
- `detecting -> active` when sustained trigger window is met.
- `active -> stabilizing` when delivery success rate recovers.
- `stabilizing -> resolved` when backlog and retries meet completion criteria.

## Entity: NotificationDeliveryRecord

Purpose: Represents one notification delivery target for one recipient.

Fields:
- `delivery_record_id` (string, required, unique)
- `notification_id` (string, required)
- `recipient_id` (string, required)
- `category` (string, required)
- `priority` (enum: `critical`, `high`, `normal`, required)
- `state` (enum: `queued`, `recovering`, `delivered`, `failed`, `expired`, required)
- `valid_until` (timestamp, required)
- `idempotency_key` (string, required, unique)
- `latest_endpoint_revision` (string, required)
- `incident_id` (string, optional, FK -> RecoveryIncident)
- `last_attempt_at` (timestamp, optional)
- `finalized_at` (timestamp, optional)

Validation rules:
- `valid_until` must be in the future at create time.
- `state=delivered|failed|expired` requires `finalized_at`.
- `idempotency_key` uniqueness enforced across all attempts and replay paths.

State transitions:
- `queued -> recovering` on trigger entry.
- `recovering -> delivered` on successful channel acknowledgment.
- `recovering -> failed` when retry budget is exhausted.
- `queued|recovering -> expired` when `valid_until` passes.

## Entity: DeliveryAttempt

Purpose: Immutable attempt history for each send/retry/failover/replay.

Fields:
- `attempt_id` (string, required, unique)
- `delivery_record_id` (string, required, FK -> NotificationDeliveryRecord)
- `attempt_type` (enum: `initial`, `retry`, `failover`, `replay`, required)
- `channel` (enum: `primary`, `backup`, required)
- `started_at` (timestamp, required)
- `completed_at` (timestamp, optional)
- `outcome` (enum: `success`, `transient_failure`, `permanent_failure`, `dedup_suppressed`, required)
- `failure_reason` (string, optional)
- `endpoint_revision_used` (string, required)

Validation rules:
- `completed_at` must be >= `started_at` when present.
- `failure_reason` is required for non-success outcomes except `dedup_suppressed`.

## Entity: ReplayJob

Purpose: Tracks operator-triggered replay operations.

Fields:
- `replay_job_id` (string, required, unique)
- `requested_by` (string, required)
- `requested_at` (timestamp, required)
- `incident_id` (string, optional, FK -> RecoveryIncident)
- `selection_filter` (object, required): categories, state filters, validity constraints
- `target_count` (integer, required)
- `processed_count` (integer, required, default `0`)
- `delivered_count` (integer, required, default `0`)
- `status` (enum: `requested`, `running`, `completed`, `partially_completed`, `failed`, required)

Validation rules:
- `target_count` must be <= 5000.
- Replay can target only non-expired, non-delivered records.

State transitions:
- `requested -> running` when accepted for execution.
- `running -> completed|partially_completed|failed` at terminal outcome.

## Entity: RecipientEndpoint

Purpose: Canonical recipient destination used by retries/replay.

Fields:
- `recipient_id` (string, required)
- `endpoint_revision` (string, required)
- `endpoint_status` (enum: `active`, `invalid`, `revoked`, required)
- `last_seen_at` (timestamp, required)
- `platform` (enum: `android`, `ios`, required)

Validation rules:
- Only `active` endpoints are eligible for send attempts.
- Latest revision must be used for each new attempt.

## Relationships

- `RecoveryIncident` 1 -> N `NotificationDeliveryRecord`
- `NotificationDeliveryRecord` 1 -> N `DeliveryAttempt`
- `ReplayJob` N -> N `NotificationDeliveryRecord` (materialized through replay selection and attempt records)
- `RecipientEndpoint` 1 -> N `NotificationDeliveryRecord` (over time via revision changes)

## Derived indexes

- Delivery status query index: `(state, category, valid_until)`
- Incident dashboard index: `(incident_id, state, last_attempt_at)`
- Replay candidate index: `(state, valid_until, category)`
- Duplicate prevention index: `(idempotency_key)` unique
