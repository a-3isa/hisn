export interface ReviveConfig {
  incidentsCollection: string;
  deliveriesCollection: string;
  attemptsCollection: string;
  replayJobsCollection: string;
  recipientEndpointsCollection: string;
  auditEventsCollection: string;
  sloReportsCollection: string;
  sustainedWindowSeconds: number;
  appFailureThresholdCount: number;
  appFailureWindowSeconds: number;
  retryCadenceSeconds: number[];
  retryRepeatSeconds: number;
  maxRetryAttempts: number;
  replayMaxRecipients: number;
  criticalCategories: string[];
  eligibleCategories: string[];
  allowUnsafeLocalAuth: boolean;
  signalSharedSecret?: string;
  recoveryEntryLatencyTargetSeconds: number;
  supportReplayLatencyTargetSeconds: number;
  backlogRecoveryTargetMinutes: number;
}

let cachedConfig: ReviveConfig | null = null;

function readInt(name: string, fallback: number, min: number): number {
  const rawValue = process.env[name];
  if (!rawValue) {
    return fallback;
  }
  const parsed = Number(rawValue);
  if (!Number.isFinite(parsed) || parsed < min) {
    return fallback;
  }
  return Math.floor(parsed);
}

function readList(name: string, fallback: string[]): string[] {
  const rawValue = process.env[name];
  if (!rawValue) {
    return [...fallback];
  }
  const items = rawValue
    .split(",")
    .map((item) => item.trim())
    .filter((item) => item.length > 0);
  return items.length > 0 ? items : [...fallback];
}

function readBool(name: string, fallback: boolean): boolean {
  const rawValue = process.env[name];
  if (!rawValue) {
    return fallback;
  }
  return rawValue.toLowerCase() === "true" || rawValue === "1";
}

export function loadReviveConfig(): ReviveConfig {
  if (cachedConfig) {
    return cachedConfig;
  }

  cachedConfig = {
    incidentsCollection: process.env.REVIVE_INCIDENTS_COLLECTION || "revive_incidents",
    deliveriesCollection: process.env.REVIVE_DELIVERIES_COLLECTION || "revive_deliveries",
    attemptsCollection: process.env.REVIVE_ATTEMPTS_COLLECTION || "revive_attempts",
    replayJobsCollection: process.env.REVIVE_REPLAY_JOBS_COLLECTION || "revive_replay_jobs",
    recipientEndpointsCollection:
      process.env.REVIVE_RECIPIENT_ENDPOINTS_COLLECTION || "revive_recipient_endpoints",
    auditEventsCollection: process.env.REVIVE_AUDIT_EVENTS_COLLECTION || "revive_audit_events",
    sloReportsCollection: process.env.REVIVE_SLO_REPORTS_COLLECTION || "revive_slo_reports",
    sustainedWindowSeconds: readInt("REVIVE_SUSTAINED_WINDOW_SECONDS", 30, 1),
    appFailureThresholdCount: readInt("REVIVE_APP_FAILURE_THRESHOLD_COUNT", 3, 1),
    appFailureWindowSeconds: readInt("REVIVE_APP_FAILURE_WINDOW_SECONDS", 300, 1),
    retryCadenceSeconds: [15, 60, 180, 600],
    retryRepeatSeconds: readInt("REVIVE_RETRY_REPEAT_SECONDS", 900, 1),
    maxRetryAttempts: readInt("REVIVE_MAX_RETRY_ATTEMPTS", 24, 1),
    replayMaxRecipients: readInt("REVIVE_MAX_REPLAY_RECIPIENTS", 5000, 1),
    criticalCategories: readList("REVIVE_CRITICAL_CATEGORIES", ["critical"]),
    eligibleCategories: readList("REVIVE_ELIGIBLE_CATEGORIES", ["critical", "high", "normal"]),
    allowUnsafeLocalAuth: readBool("REVIVE_ALLOW_UNSAFE_LOCAL_AUTH", false),
    signalSharedSecret: process.env.REVIVE_SIGNAL_SHARED_SECRET,
    recoveryEntryLatencyTargetSeconds: readInt("REVIVE_SC003_TARGET_SECONDS", 60, 1),
    supportReplayLatencyTargetSeconds: readInt("REVIVE_SC005_TARGET_SECONDS", 300, 1),
    backlogRecoveryTargetMinutes: readInt("REVIVE_SC006_TARGET_MINUTES", 60, 1),
  };

  return cachedConfig;
}

export function clearReviveConfigCacheForTests(): void {
  cachedConfig = null;
}
