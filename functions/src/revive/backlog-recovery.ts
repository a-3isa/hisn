import {resolveIncident, resolveIncidentToStabilizing} from "./incident-lifecycle";
import {emitReviveMetric} from "./metrics";
import type {ReviveRepository} from "./repositories";
import {executeRecoveryAttempt} from "./retry-engine";

export interface BacklogRecoveryResult {
  incidentId: string;
  processed: number;
  delivered: number;
  failed: number;
  remaining: number;
}

export async function processIncidentBacklog(
  repository: ReviveRepository,
  incidentId: string,
  maxItems = 500,
): Promise<BacklogRecoveryResult> {
  const backlog = await repository.listIncidentBacklog(incidentId, maxItems);
  let processed = 0;
  let delivered = 0;
  let failed = 0;
  let remaining = 0;

  for (const record of backlog) {
    if (record.state === "delivered" || record.state === "expired") {
      continue;
    }
    const updated = await executeRecoveryAttempt(repository, record);
    processed += 1;
    if (updated.state === "delivered") {
      delivered += 1;
    } else if (updated.state === "failed" || updated.state === "expired") {
      failed += 1;
    } else {
      remaining += 1;
    }
  }

  const incident = await repository.getIncident(incidentId);
  if (incident) {
    const updatedIncident = remaining > 0 ?
      resolveIncidentToStabilizing(incident) :
      resolveIncident(incident);
    await repository.saveIncident(updatedIncident);
  }

  emitReviveMetric("revive.backlog.processed", {
    incidentId,
    processed,
    delivered,
    failed,
    remaining,
  });

  return {incidentId, processed, delivered, failed, remaining};
}
