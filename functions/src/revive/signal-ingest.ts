import {writeSignalAcceptedAudit} from "./audit-log";
import {HttpError} from "./errors";
import {applySignalToIncident} from "./incident-lifecycle";
import {emitReviveMetric} from "./metrics";
import type {ReviveRepository} from "./repositories";
import type {SignalIngestRequest, SignalIngestResponse, SignalType} from "./types";
import {SIGNAL_TYPES} from "./types";

function isSignalType(value: unknown): value is SignalType {
  return typeof value === "string" &&
    SIGNAL_TYPES.includes(value as SignalType);
}

function validateSignalPayload(payload: unknown): SignalIngestRequest {
  if (!payload || typeof payload !== "object") {
    throw new HttpError(400, "invalid_payload", "Body must be a valid JSON object");
  }

  const typedPayload = payload as Record<string, unknown>;
  if (!isSignalType(typedPayload.signalType)) {
    throw new HttpError(400, "invalid_payload", "signalType is required and must be valid");
  }
  if (typeof typedPayload.observedAt !== "string") {
    throw new HttpError(400, "invalid_payload", "observedAt is required");
  }
  if (typeof typedPayload.source !== "string" || typedPayload.source.trim().length === 0) {
    throw new HttpError(400, "invalid_payload", "source is required");
  }

  return {
    signalType: typedPayload.signalType,
    observedAt: typedPayload.observedAt,
    source: typedPayload.source.trim(),
    sustainedWindowSeconds:
      typeof typedPayload.sustainedWindowSeconds === "number" ?
        typedPayload.sustainedWindowSeconds :
        undefined,
    consecutiveFailures:
      typeof typedPayload.consecutiveFailures === "number" ?
        typedPayload.consecutiveFailures :
        undefined,
    failureWindowSeconds:
      typeof typedPayload.failureWindowSeconds === "number" ?
        typedPayload.failureWindowSeconds :
        undefined,
    metadata:
      typedPayload.metadata && typeof typedPayload.metadata === "object" ?
        typedPayload.metadata as Record<string, unknown> :
        undefined,
  };
}

export async function ingestReviveSignal(
  repository: ReviveRepository,
  payload: unknown,
): Promise<SignalIngestResponse> {
  const signal = validateSignalPayload(payload);
  const currentIncident = await repository.findOpenIncidentBySignal(signal.signalType);
  const lifecycleResult = applySignalToIncident(
    currentIncident,
    signal,
    () => repository.newId("incident"),
  );

  await repository.saveIncident(lifecycleResult.incident);
  await writeSignalAcceptedAudit(
    repository,
    lifecycleResult.incident.incident_id,
    signal.signalType,
    signal.source,
  );

  emitReviveMetric("revive.signal.accepted", {
    signalType: signal.signalType,
    incidentId: lifecycleResult.incident.incident_id,
    status: lifecycleResult.incident.status,
    activated: lifecycleResult.activated,
    source: signal.source,
  });

  return {
    incidentId: lifecycleResult.incident.incident_id,
    status: lifecycleResult.incident.status === "active" ? "active" : "detecting",
    acceptedAt: new Date().toISOString(),
  };
}
