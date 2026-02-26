import type {Request, Response} from "firebase-functions/v1";
import {HttpError} from "./errors";
import {emitReviveMetric} from "./metrics";
import type {ReviveRepository} from "./repositories";
import type {RecoveryIncident, ReviveAuthContext} from "./types";

function assertValidIdentifier(value: string, fieldName: string): void {
  if (!value || !/^[A-Za-z0-9_-]{3,}$/.test(value)) {
    throw new HttpError(400, "invalid_request", `${fieldName} is invalid`);
  }
}

function toApiIncident(incident: RecoveryIncident): Record<string, unknown> {
  return {
    incidentId: incident.incident_id,
    status: incident.status,
    triggerSources: incident.trigger_sources,
    startedAt: incident.started_at.toDate().toISOString(),
    resolvedAt: incident.resolved_at?.toDate().toISOString() || null,
    impactedCategories: incident.impact_scope.categories,
  };
}

export async function handleGetIncident(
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

  emitReviveMetric("revive.http.incident_read", {
    incidentId,
    requestedBy: authContext.uid,
    path: request.path,
  });
  response.status(200).json(toApiIncident(incident));
}
