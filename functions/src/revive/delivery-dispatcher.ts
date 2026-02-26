import * as admin from "firebase-admin";
import {buildIdempotencyKey, shouldSuppressDuplicate} from "./deduplication";
import {resolveLatestActiveEndpoint} from "./endpoint-resolver";
import {emitReviveMetric} from "./metrics";
import type {ReviveRepository} from "./repositories";
import type {
  AttemptOutcome,
  DeliveryChannel,
  NotificationDeliveryRecord,
} from "./types";

const PERMANENT_FAILURE_CODES = new Set<string>([
  "messaging/invalid-registration-token",
  "messaging/registration-token-not-registered",
  "messaging/invalid-argument",
  "messaging/mismatched-credential",
]);

export interface DeliveryDispatchResult {
  outcome: AttemptOutcome;
  failureReason?: string;
  messageId?: string;
  channel: DeliveryChannel;
  endpointRevisionUsed: string;
  idempotencyKey: string;
}

function classifyFailureCode(code: string | undefined): "permanent" | "transient" {
  if (!code) {
    return "transient";
  }
  return PERMANENT_FAILURE_CODES.has(code) ? "permanent" : "transient";
}

export async function dispatchDeliveryAttempt(
  repository: ReviveRepository,
  record: NotificationDeliveryRecord,
  channel: DeliveryChannel,
): Promise<DeliveryDispatchResult> {
  const endpoint = await resolveLatestActiveEndpoint(repository, record.recipient_id);
  if (!endpoint.endpoint_token) {
    return {
      outcome: "permanent_failure",
      failureReason: "missing_endpoint_token",
      channel,
      endpointRevisionUsed: endpoint.endpoint_revision,
      idempotencyKey: buildIdempotencyKey(
        record.notification_id,
        record.recipient_id,
        channel,
        endpoint.endpoint_revision,
      ),
    };
  }

  const idempotencyKey = buildIdempotencyKey(
    record.notification_id,
    record.recipient_id,
    channel,
    endpoint.endpoint_revision,
  );
  const dedupeResult = await shouldSuppressDuplicate(
    repository,
    record.notification_id,
    record.recipient_id,
    idempotencyKey,
  );
  if (dedupeResult.suppress) {
    emitReviveMetric("revive.delivery.dedup_suppressed", {
      deliveryRecordId: record.delivery_record_id,
      recipientId: record.recipient_id,
      channel,
      reason: dedupeResult.reason,
    });
    return {
      outcome: "dedup_suppressed",
      failureReason: dedupeResult.reason,
      channel,
      endpointRevisionUsed: endpoint.endpoint_revision,
      idempotencyKey,
    };
  }

  const message: admin.messaging.Message = {
    token: endpoint.endpoint_token,
    data: {
      notification_id: record.notification_id,
      recipient_id: record.recipient_id,
      category: record.category,
      revive_route: channel,
      revive_source: "revive_dispatcher",
    },
    android: {priority: "high"},
    apns: {
      headers: {
        "apns-push-type": "background",
        "apns-priority": "5",
      },
      payload: {aps: {"content-available": 1}},
    },
  };

  try {
    const messageId = await admin.messaging().send(message);
    emitReviveMetric("revive.delivery.success", {
      deliveryRecordId: record.delivery_record_id,
      recipientId: record.recipient_id,
      channel,
      messageId,
    });
    return {
      outcome: "success",
      messageId,
      channel,
      endpointRevisionUsed: endpoint.endpoint_revision,
      idempotencyKey,
    };
  } catch (error) {
    const firebaseError = error as {code?: string; message?: string};
    const failureType = classifyFailureCode(firebaseError.code);
    const reason = firebaseError.code || firebaseError.message || "send_failed";
    emitReviveMetric("revive.delivery.failure", {
      deliveryRecordId: record.delivery_record_id,
      recipientId: record.recipient_id,
      channel,
      failureType,
      reason,
    });
    return {
      outcome: failureType === "permanent" ? "permanent_failure" : "transient_failure",
      failureReason: reason,
      channel,
      endpointRevisionUsed: endpoint.endpoint_revision,
      idempotencyKey,
    };
  }
}
