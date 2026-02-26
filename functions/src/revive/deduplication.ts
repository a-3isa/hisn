import type {ReviveRepository} from "./repositories";

export interface DeduplicationResult {
  suppress: boolean;
  reason?: string;
}

export function buildIdempotencyKey(
  notificationId: string,
  recipientId: string,
  channel: string,
  endpointRevision: string,
): string {
  return `${notificationId}:${recipientId}:${channel}:${endpointRevision}`;
}

export function buildRecipientNotificationKey(
  notificationId: string,
  recipientId: string,
): string {
  return `${notificationId}:${recipientId}`;
}

export async function shouldSuppressDuplicate(
  repository: ReviveRepository,
  notificationId: string,
  recipientId: string,
  idempotencyKey: string,
): Promise<DeduplicationResult> {
  const deliveredRecord = await repository.findDeliveredRecord(notificationId, recipientId);
  if (deliveredRecord) {
    return {suppress: true, reason: "recipient_already_delivered"};
  }

  const matchingRecord = await repository.findDeliveryByIdempotencyKey(idempotencyKey);
  if (matchingRecord && matchingRecord.state === "delivered") {
    return {suppress: true, reason: "idempotency_key_already_delivered"};
  }

  return {suppress: false};
}
