import {Timestamp} from "firebase-admin/firestore";
import {loadReviveConfig} from "./config";
import {emitReviveMetric} from "./metrics";
import type {AuditEventRecord, ReviveRepository} from "./repositories";
import type {RecoveryIncident, SloAggregation} from "./types";

interface MonthWindow {
  reportMonth: string;
  start: FirebaseFirestore.Timestamp;
  end: FirebaseFirestore.Timestamp;
}

function buildMonthWindow(referenceDate = new Date()): MonthWindow {
  const utcYear = referenceDate.getUTCFullYear();
  const utcMonth = referenceDate.getUTCMonth();
  const monthStart = new Date(Date.UTC(utcYear, utcMonth - 1, 1, 0, 0, 0));
  const monthEnd = new Date(Date.UTC(utcYear, utcMonth, 1, 0, 0, 0));
  const month = `${monthStart.getUTCFullYear()}-${String(monthStart.getUTCMonth() + 1)
    .padStart(2, "0")}`;
  return {
    reportMonth: month,
    start: Timestamp.fromDate(monthStart),
    end: Timestamp.fromDate(monthEnd),
  };
}

function ratio(numerator: number, denominator: number): number | null {
  if (denominator <= 0) {
    return null;
  }
  return numerator / denominator;
}

function parseIsoTimestamp(value: unknown): Date | null {
  if (typeof value !== "string") {
    return null;
  }
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) {
    return null;
  }
  return parsed;
}

function recoveryEntryLatencySeconds(incident: RecoveryIncident): number | null {
  const firstObserved = Object.values(incident.source_observations)
    .map((source) => source?.first_observed_at)
    .filter((value): value is FirebaseFirestore.Timestamp => !!value)
    .sort((a, b) => a.toMillis() - b.toMillis())[0];
  if (!firstObserved) {
    return null;
  }
  return (incident.started_at.toMillis() - firstObserved.toMillis()) / 1000;
}

function calculateSc005Compliance(
  events: AuditEventRecord[],
  maxLatencySeconds: number,
): {compliant: number; total: number} {
  let total = 0;
  let compliant = 0;
  for (const event of events) {
    const statusViewedAt = parseIsoTimestamp(event.payload.status_viewed_at);
    const replayRequestedAt = parseIsoTimestamp(event.payload.replay_requested_at);
    if (!statusViewedAt || !replayRequestedAt) {
      continue;
    }
    total += 1;
    const latencySeconds = (replayRequestedAt.getTime() - statusViewedAt.getTime()) / 1000;
    if (latencySeconds <= maxLatencySeconds) {
      compliant += 1;
    }
  }
  return {compliant, total};
}

export async function runMonthlySloAggregation(
  repository: ReviveRepository,
  referenceDate = new Date(),
): Promise<SloAggregation> {
  const config = loadReviveConfig();
  const window = buildMonthWindow(referenceDate);
  const deliveries = await repository.listDeliveriesWithinWindow(window.start, window.end);
  const incidents = await repository.listIncidentsWithinWindow(window.start, window.end);
  const deliveryAttemptEvents = await repository.listAuditEventsByType(
    "delivery_attempt",
    window.start,
    window.end,
  );
  const statusToReplayEvents = await repository.listAuditEventsByType(
    "status_to_replay_latency",
    window.start,
    window.end,
  );

  const criticalDeliveries = deliveries.filter((item) =>
    item.priority === "critical" && item.state === "delivered" && !!item.finalized_at,
  );
  const sc001Compliant = criticalDeliveries.filter((item) => {
    if (!item.finalized_at) {
      return false;
    }
    const latencySeconds = (item.finalized_at.toMillis() - item.created_at.toMillis()) / 1000;
    return latencySeconds <= 120;
  }).length;

  const outageDeliveries = deliveries.filter((item) =>
    !!item.incident_id && item.state === "delivered" && !!item.finalized_at,
  );
  const sc002Compliant = outageDeliveries.filter((item) => {
    if (!item.finalized_at) {
      return false;
    }
    const latencySeconds = (item.finalized_at.toMillis() - item.created_at.toMillis()) / 1000;
    return latencySeconds <= 600;
  }).length;

  const incidentRecoveryLatencies = incidents
    .map((incident) => recoveryEntryLatencySeconds(incident))
    .filter((value): value is number => value !== null);
  const sc003Compliant = incidentRecoveryLatencies.filter((latency) =>
    latency <= config.recoveryEntryLatencyTargetSeconds,
  ).length;

  const dedupeSuppressed = deliveryAttemptEvents.filter((event) =>
    event.payload.outcome === "dedup_suppressed",
  ).length;
  const sc004Value = ratio(dedupeSuppressed, Math.max(deliveryAttemptEvents.length, 1));

  const sc005 = calculateSc005Compliance(
    statusToReplayEvents,
    config.supportReplayLatencyTargetSeconds,
  );

  let sc006Eligible = 0;
  let sc006Compliant = 0;
  for (const incident of incidents) {
    if (!incident.resolved_at) {
      continue;
    }
    const records = await repository.listAllIncidentDeliveries(incident.incident_id, 10000);
    const resolvedMillis = incident.resolved_at.toMillis();
    const targetMillis = resolvedMillis + config.backlogRecoveryTargetMinutes * 60 * 1000;
    const eligibleRecords = records.filter((record) =>
      record.valid_until.toMillis() > resolvedMillis,
    );
    const recoveredRecords = eligibleRecords.filter((record) =>
      record.state === "delivered" &&
      !!record.finalized_at &&
      record.finalized_at.toMillis() <= targetMillis,
    );
    sc006Eligible += eligibleRecords.length;
    sc006Compliant += recoveredRecords.length;
  }

  const report: SloAggregation = {
    report_month: window.reportMonth,
    generated_at: Timestamp.now(),
    sc_001_critical_under_2m_rate: ratio(sc001Compliant, criticalDeliveries.length),
    sc_002_single_route_under_10m_rate: ratio(sc002Compliant, outageDeliveries.length),
    sc_003_recovery_entry_under_1m_rate: ratio(
      sc003Compliant,
      incidentRecoveryLatencies.length,
    ),
    sc_004_duplicate_rate: sc004Value,
    sc_005_support_action_under_5m_rate: ratio(sc005.compliant, sc005.total),
    sc_006_backlog_recovery_under_60m_rate: ratio(sc006Compliant, sc006Eligible),
    sample_sizes: {
      sc001: criticalDeliveries.length,
      sc002: outageDeliveries.length,
      sc003: incidentRecoveryLatencies.length,
      sc004: deliveryAttemptEvents.length,
      sc005: sc005.total,
      sc006: sc006Eligible,
    },
  };

  await repository.saveSloReport(report);
  emitReviveMetric("revive.slo.monthly_report_generated", {
    reportMonth: report.report_month,
    sc001: report.sc_001_critical_under_2m_rate,
    sc002: report.sc_002_single_route_under_10m_rate,
    sc003: report.sc_003_recovery_entry_under_1m_rate,
    sc004: report.sc_004_duplicate_rate,
    sc005: report.sc_005_support_action_under_5m_rate,
    sc006: report.sc_006_backlog_recovery_under_60m_rate,
  });

  return report;
}
