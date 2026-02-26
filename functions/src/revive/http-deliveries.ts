import type {Request, Response} from "firebase-functions/v1";
import {HttpError} from "./errors";
import {emitReviveMetric} from "./metrics";
import type {ReviveRepository} from "./repositories";
import {recordStatusViewTimestamp} from "./status-query";
import type {DeliveryState, NotificationDeliveryRecord, ReviveAuthContext} from "./types";

const ALLOWED_STATES: DeliveryState[] = [
  "queued",
  "recovering",
  "delivered",
  "failed",
  "expired",
];

function assertValidIdentifier(value: string, fieldName: string): void {
  if (!value || !/^[A-Za-z0-9_-]{3,}$/.test(value)) {
    throw new HttpError(400, "invalid_request", `${fieldName} is invalid`);
  }
}

function parseState(stateValue: unknown): DeliveryState | undefined {
  if (typeof stateValue !== "string" || stateValue.length === 0) {
    return undefined;
  }
  if (!ALLOWED_STATES.includes(stateValue as DeliveryState)) {
    throw new HttpError(400, "invalid_request", "state query param is invalid");
  }
  return stateValue as DeliveryState;
}

function parsePageSize(value: unknown): number {
  if (value === undefined || value === null || value === "") {
    return 100;
  }
  const parsed = Number(value);
  if (!Number.isInteger(parsed) || parsed < 1 || parsed > 500) {
    throw new HttpError(400, "invalid_request", "pageSize must be integer between 1 and 500");
  }
  return parsed;
}

function parseCsvList(value: unknown): string[] | undefined {
  if (typeof value !== "string" || value.trim().length === 0) {
    return undefined;
  }
  return value
    .split(",")
    .map((item) => item.trim())
    .filter((item) => item.length > 0);
}

function toApiDelivery(record: NotificationDeliveryRecord): Record<string, unknown> {
  return {
    deliveryRecordId: record.delivery_record_id,
    notificationId: record.notification_id,
    recipientId: record.recipient_id,
    category: record.category,
    state: record.state,
    validUntil: record.valid_until.toDate().toISOString(),
    incidentId: record.incident_id || null,
    idempotencyKey: record.idempotency_key,
    lastAttemptAt: record.last_attempt_at?.toDate().toISOString() || null,
    failureReason: record.failure_reason || null,
  };
}

function filterForResponse(
  items: NotificationDeliveryRecord[],
  categories: string[] | undefined,
  onlyUnexpired: boolean,
): NotificationDeliveryRecord[] {
  return items.filter((item) => {
    if (categories && categories.length > 0 && !categories.includes(item.category)) {
      return false;
    }
    if (onlyUnexpired && item.valid_until.toMillis() <= Date.now()) {
      return false;
    }
    return true;
  });
}

export async function handleListIncidentDeliveries(
  request: Request,
  response: Response,
  repository: ReviveRepository,
  authContext: ReviveAuthContext,
  incidentId: string,
): Promise<void> {
  assertValidIdentifier(incidentId, "incidentId");
  const incident = await repository.getIncident(incidentId);
  if (!incident) {
    throw new HttpError(404, "not_found", "Incident not found", {incidentId});
  }

  const state = parseState(request.query.state);
  const pageSize = parsePageSize(request.query.pageSize);
  const pageToken = typeof request.query.pageToken === "string" ? request.query.pageToken : undefined;
  const categories = parseCsvList(request.query.categories);
  const onlyUnexpired = request.query.onlyUnexpired === "true";

  const listResult = await repository.listIncidentDeliveries(incidentId, {
    state,
    pageSize,
    pageToken,
  });
  const filteredItems = filterForResponse(listResult.items, categories, onlyUnexpired);

  await recordStatusViewTimestamp(repository, incidentId, authContext.uid, {
    state: state || null,
    categories: categories || [],
    pageSize,
    pageToken: pageToken || null,
    onlyUnexpired,
  });

  emitReviveMetric("revive.http.deliveries_read", {
    incidentId,
    requestedBy: authContext.uid,
    state: state || "all",
    pageSize,
    itemCount: filteredItems.length,
  });

  response.status(200).json({
    items: filteredItems.map((item) => toApiDelivery(item)),
    nextPageToken: listResult.nextPageToken,
  });
}
