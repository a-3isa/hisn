import {Timestamp} from "firebase-admin/firestore";
import {writeDeliveryAttemptAudit} from "./audit-log";
import {loadReviveConfig} from "./config";
import {dispatchDeliveryAttempt} from "./delivery-dispatcher";
import {classifyAttemptType, selectDeliveryChannel} from "./failover-routing";
import {emitReviveMetric} from "./metrics";
import type {ReviveRepository} from "./repositories";
import type {AttemptType, DeliveryAttempt, NotificationDeliveryRecord} from "./types";

export function getRetryDelaySeconds(attemptNumber: number): number {
  const config = loadReviveConfig();
  if (attemptNumber <= config.retryCadenceSeconds.length) {
    return config.retryCadenceSeconds[attemptNumber - 1];
  }
  return config.retryRepeatSeconds;
}

function isExpired(record: NotificationDeliveryRecord): boolean {
  const now = Timestamp.now();
  return record.valid_until.toMillis() <= now.toMillis();
}

function withRetrySchedule(
  record: NotificationDeliveryRecord,
  attemptNumber: number,
): NotificationDeliveryRecord {
  const now = Timestamp.now();
  const delaySeconds = getRetryDelaySeconds(attemptNumber);
  const nextRetryAt = Timestamp.fromMillis(
    now.toMillis() + delaySeconds * 1000,
  );
  return {
    ...record,
    state: "recovering",
    attempt_count: attemptNumber,
    last_attempt_at: now,
    next_retry_at: nextRetryAt,
    updated_at: now,
  };
}

export async function executeRecoveryAttempt(
  repository: ReviveRepository,
  record: NotificationDeliveryRecord,
  attemptTypeOverride?: AttemptType,
): Promise<NotificationDeliveryRecord> {
  const config = loadReviveConfig();
  const now = Timestamp.now();
  if (isExpired(record)) {
    const expiredRecord: NotificationDeliveryRecord = {
      ...record,
      state: "expired",
      finalized_at: now,
      failure_reason: "validity_window_expired",
      updated_at: now,
    };
    await repository.saveDeliveryRecord(expiredRecord);
    return expiredRecord;
  }

  const attemptNumber = (record.attempt_count || 0) + 1;
  const channel = selectDeliveryChannel(attemptNumber);
  const dispatch = await dispatchDeliveryAttempt(repository, record, channel);
  const attemptType = attemptTypeOverride ||
    (classifyAttemptType(attemptNumber) as AttemptType);

  const attempt: DeliveryAttempt = {
    attempt_id: repository.newId("attempt"),
    delivery_record_id: record.delivery_record_id,
    attempt_type: attemptType,
    channel: dispatch.channel,
    started_at: now,
    completed_at: Timestamp.now(),
    outcome: dispatch.outcome,
    failure_reason: dispatch.failureReason,
    endpoint_revision_used: dispatch.endpointRevisionUsed,
    message_id: dispatch.messageId,
  };

  let nextRecord: NotificationDeliveryRecord;
  if (dispatch.outcome === "success" || dispatch.outcome === "dedup_suppressed") {
    nextRecord = {
      ...record,
      state: "delivered",
      idempotency_key: dispatch.idempotencyKey,
      latest_endpoint_revision: dispatch.endpointRevisionUsed,
      attempt_count: attemptNumber,
      last_attempt_at: now,
      finalized_at: now,
      failure_reason: dispatch.outcome === "dedup_suppressed" ? dispatch.failureReason : undefined,
      updated_at: now,
    };
  } else if (dispatch.outcome === "permanent_failure") {
    nextRecord = {
      ...record,
      state: "failed",
      idempotency_key: dispatch.idempotencyKey,
      latest_endpoint_revision: dispatch.endpointRevisionUsed,
      attempt_count: attemptNumber,
      last_attempt_at: now,
      finalized_at: now,
      failure_reason: dispatch.failureReason || "permanent_failure",
      updated_at: now,
    };
  } else if (attemptNumber >= config.maxRetryAttempts) {
    nextRecord = {
      ...record,
      state: "failed",
      idempotency_key: dispatch.idempotencyKey,
      latest_endpoint_revision: dispatch.endpointRevisionUsed,
      attempt_count: attemptNumber,
      last_attempt_at: now,
      finalized_at: now,
      failure_reason: "retry_budget_exhausted",
      updated_at: now,
    };
  } else {
    nextRecord = withRetrySchedule(
      {
        ...record,
        idempotency_key: dispatch.idempotencyKey,
        latest_endpoint_revision: dispatch.endpointRevisionUsed,
      },
      attemptNumber,
    );
  }

  await repository.saveAttempt(attempt);
  await repository.saveDeliveryRecord(nextRecord);
  await writeDeliveryAttemptAudit(repository, nextRecord, attempt);

  emitReviveMetric("revive.retry.attempt_processed", {
    deliveryRecordId: record.delivery_record_id,
    outcome: dispatch.outcome,
    state: nextRecord.state,
    attemptNumber,
    channel,
  });

  return nextRecord;
}
