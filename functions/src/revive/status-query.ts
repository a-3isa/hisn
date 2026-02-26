import {writeStatusViewAudit} from "./audit-log";
import {HttpError} from "./errors";
import type {ReviveRepository} from "./repositories";
import type {
  DeliveryState,
  NotificationDeliveryRecord,
  StatusQueryFilters,
  StatusQueryResult,
} from "./types";

const DELIVERY_STATES: DeliveryState[] = [
  "queued",
  "recovering",
  "delivered",
  "failed",
  "expired",
];

function normalizeStates(input?: string[]): DeliveryState[] {
  if (!input || input.length === 0) {
    return DELIVERY_STATES;
  }
  const validStates = input
    .map((item) => item.trim().toLowerCase())
    .filter((item): item is DeliveryState => DELIVERY_STATES.includes(item as DeliveryState));
  return validStates.length > 0 ? validStates : DELIVERY_STATES;
}

function matchesFilters(
  record: NotificationDeliveryRecord,
  filters: StatusQueryFilters,
): boolean {
  if (filters.categories && filters.categories.length > 0) {
    if (!filters.categories.includes(record.category)) {
      return false;
    }
  }
  if (filters.onlyUnexpired && record.state !== "expired") {
    return record.valid_until.toMillis() > Date.now();
  }
  return true;
}

export async function runOperatorStatusQuery(
  repository: ReviveRepository,
  incidentId: string,
  filters: StatusQueryFilters,
  requestedBy: string,
): Promise<StatusQueryResult> {
  const incident = await repository.getIncident(incidentId);
  if (!incident) {
    throw new HttpError(404, "not_found", "Incident not found", {incidentId});
  }

  const states = normalizeStates(filters.states);
  const itemsByState = await Promise.all(
    states.map((state) =>
      repository.listIncidentDeliveries(incidentId, {state, pageSize: 100}),
    ),
  );
  const mergedItems = itemsByState
    .flatMap((result) => result.items)
    .filter((item) => matchesFilters(item, filters))
    .slice(0, 200);

  const counts: Record<DeliveryState, number> = {
    queued: await repository.countIncidentDeliveries(incidentId, "queued"),
    recovering: await repository.countIncidentDeliveries(incidentId, "recovering"),
    delivered: await repository.countIncidentDeliveries(incidentId, "delivered"),
    failed: await repository.countIncidentDeliveries(incidentId, "failed"),
    expired: await repository.countIncidentDeliveries(incidentId, "expired"),
  };

  await writeStatusViewAudit(repository, requestedBy, incidentId, {
    states,
    categories: filters.categories || [],
    onlyUnexpired: filters.onlyUnexpired === true,
  });

  return {
    incident_id: incidentId,
    generated_at: new Date().toISOString(),
    counts,
    items: mergedItems,
  };
}

export async function recordStatusViewTimestamp(
  repository: ReviveRepository,
  incidentId: string,
  requestedBy: string,
  filters: Record<string, unknown>,
): Promise<void> {
  await writeStatusViewAudit(repository, requestedBy, incidentId, filters);
}
