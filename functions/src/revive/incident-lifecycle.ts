import {Timestamp} from "firebase-admin/firestore";
import {loadReviveConfig} from "./config";
import {HttpError} from "./errors";
import type {
  RecoveryIncident,
  SignalIngestRequest,
  SignalType,
  SourceObservation,
} from "./types";

export interface IncidentLifecycleResult {
  incident: RecoveryIncident;
  activated: boolean;
}

function toTimestamp(isoDate: string): FirebaseFirestore.Timestamp {
  const parsed = new Date(isoDate);
  if (Number.isNaN(parsed.getTime())) {
    throw new HttpError(400, "invalid_payload", "observedAt must be a valid ISO timestamp");
  }
  return Timestamp.fromDate(parsed);
}

function ensureAppFailureSignalIsValid(signal: SignalIngestRequest): void {
  const config = loadReviveConfig();
  if (signal.signalType !== "app_failure_threshold") {
    return;
  }
  const consecutiveFailures = signal.consecutiveFailures ?? 0;
  const failureWindowSeconds = signal.failureWindowSeconds ?? config.appFailureWindowSeconds;

  if (consecutiveFailures < config.appFailureThresholdCount) {
    throw new HttpError(
      400,
      "invalid_payload",
      "consecutiveFailures does not meet app failure threshold",
      {
        consecutiveFailures,
        required: config.appFailureThresholdCount,
      },
    );
  }

  if (failureWindowSeconds > config.appFailureWindowSeconds) {
    throw new HttpError(
      400,
      "invalid_payload",
      "failureWindowSeconds exceeds configured threshold window",
      {
        failureWindowSeconds,
        maxAllowed: config.appFailureWindowSeconds,
      },
    );
  }
}

function mergeTriggerSources(existing: SignalType[], nextSignal: SignalType): SignalType[] {
  const set = new Set<SignalType>(existing);
  set.add(nextSignal);
  return Array.from(set);
}

function upsertObservation(
  incident: RecoveryIncident,
  signal: SignalIngestRequest,
  observedAt: FirebaseFirestore.Timestamp,
): SourceObservation {
  const existingObservation = incident.source_observations[signal.signalType];
  const nextObservationBase: SourceObservation = {
    first_observed_at: existingObservation?.first_observed_at || observedAt,
    last_observed_at: observedAt,
    consecutive_count: (existingObservation?.consecutive_count || 0) + 1,
  };
  const nextObservation: SourceObservation = {
    ...nextObservationBase,
    ...(signal.consecutiveFailures !== undefined ?
      {last_consecutive_failures: signal.consecutiveFailures} :
      {}),
    ...(signal.failureWindowSeconds !== undefined ?
      {last_failure_window_seconds: signal.failureWindowSeconds} :
      {}),
  };
  incident.source_observations[signal.signalType] = nextObservation;
  return nextObservation;
}

function shouldActivateIncident(
  observation: SourceObservation,
  sustainedWindowSeconds: number,
): boolean {
  const elapsedSeconds =
    observation.last_observed_at.seconds - observation.first_observed_at.seconds;
  return elapsedSeconds >= sustainedWindowSeconds;
}

export function applySignalToIncident(
  currentIncident: RecoveryIncident | null,
  signal: SignalIngestRequest,
  incidentIdFactory: () => string,
): IncidentLifecycleResult {
  ensureAppFailureSignalIsValid(signal);
  const config = loadReviveConfig();
  const observedAt = toTimestamp(signal.observedAt);
  const now = Timestamp.now();
  const sustainedWindowSeconds = signal.sustainedWindowSeconds || config.sustainedWindowSeconds;

  if (!currentIncident) {
    const incident: RecoveryIncident = {
      incident_id: incidentIdFactory(),
      status: "detecting",
      trigger_sources: [signal.signalType],
      started_at: observedAt,
      sustained_window_seconds: sustainedWindowSeconds,
      impact_scope: {categories: [], estimated_recipients: 0},
      source_observations: {
        [signal.signalType]: {
          first_observed_at: observedAt,
          last_observed_at: observedAt,
          consecutive_count: 1,
          ...(signal.consecutiveFailures !== undefined ?
            {last_consecutive_failures: signal.consecutiveFailures} :
            {}),
          ...(signal.failureWindowSeconds !== undefined ?
            {last_failure_window_seconds: signal.failureWindowSeconds} :
            {}),
        },
      },
      created_at: now,
      updated_at: now,
    };
    return {incident, activated: false};
  }

  const incident: RecoveryIncident = {
    ...currentIncident,
    trigger_sources: mergeTriggerSources(currentIncident.trigger_sources, signal.signalType),
    sustained_window_seconds: sustainedWindowSeconds,
    source_observations: {...currentIncident.source_observations},
    updated_at: now,
  };

  const observation = upsertObservation(incident, signal, observedAt);
  const activated = incident.status === "detecting" &&
    shouldActivateIncident(observation, sustainedWindowSeconds);
  if (activated) {
    incident.status = "active";
    incident.started_at = observation.first_observed_at;
  }
  return {incident, activated};
}

export function resolveIncidentToStabilizing(incident: RecoveryIncident): RecoveryIncident {
  return {
    ...incident,
    status: "stabilizing",
    updated_at: Timestamp.now(),
  };
}

export function resolveIncident(incident: RecoveryIncident): RecoveryIncident {
  const now = Timestamp.now();
  return {
    ...incident,
    status: "resolved",
    resolved_at: now,
    updated_at: now,
  };
}
