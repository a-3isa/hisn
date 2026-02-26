import type {DeliveryAttempt, NotificationDeliveryRecord, ReplayJob, ReplaySelection} from "./types";
import type {ReviveRepository} from "./repositories";

export async function writeSignalAcceptedAudit(
  repository: ReviveRepository,
  incidentId: string,
  signalType: string,
  source: string,
): Promise<void> {
  await repository.writeAuditEvent("signal_accepted", {
    incidentId,
    signalType,
    source,
  });
}

export async function writeDeliveryAttemptAudit(
  repository: ReviveRepository,
  delivery: NotificationDeliveryRecord,
  attempt: DeliveryAttempt,
): Promise<void> {
  await repository.writeAuditEvent("delivery_attempt", {
    delivery_record_id: delivery.delivery_record_id,
    notification_id: delivery.notification_id,
    recipient_id: delivery.recipient_id,
    state: delivery.state,
    attempt_id: attempt.attempt_id,
    attempt_type: attempt.attempt_type,
    channel: attempt.channel,
    outcome: attempt.outcome,
    failure_reason: attempt.failure_reason || null,
    started_at: attempt.started_at.toDate().toISOString(),
    completed_at: attempt.completed_at?.toDate().toISOString() || null,
  });
}

export async function writeReplayJobAudit(
  repository: ReviveRepository,
  replayJob: ReplayJob,
): Promise<void> {
  await repository.writeAuditEvent("replay_job", {
    replay_job_id: replayJob.replay_job_id,
    requested_by: replayJob.requested_by,
    incident_id: replayJob.incident_id || null,
    status: replayJob.status,
    target_count: replayJob.target_count,
    processed_count: replayJob.processed_count,
    delivered_count: replayJob.delivered_count,
    failed_count: replayJob.failed_count,
    skipped_count: replayJob.skipped_count,
    requested_at: replayJob.requested_at.toDate().toISOString(),
    completed_at: replayJob.completed_at?.toDate().toISOString() || null,
    selection: replayJob.selection_filter,
  });
}

export async function writeReplayRequestedAudit(
  repository: ReviveRepository,
  requestedBy: string,
  incidentId: string | undefined,
  selection: ReplaySelection,
): Promise<void> {
  await repository.writeAuditEvent("replay_requested", {
    requested_by: requestedBy,
    incident_id: incidentId || null,
    selection,
  });
}

export async function writeStatusViewAudit(
  repository: ReviveRepository,
  requestedBy: string,
  incidentId: string,
  filters: Record<string, unknown>,
): Promise<void> {
  await repository.writeAuditEvent("status_viewed", {
    requested_by: requestedBy,
    incident_id: incidentId,
    filters,
    viewed_at: new Date().toISOString(),
  });
}

export async function writeReplayExecutionLatencyAudit(
  repository: ReviveRepository,
  replayJobId: string,
  requestedBy: string,
  statusViewAtIso: string,
  replayRequestedAtIso: string,
): Promise<void> {
  await repository.writeAuditEvent("status_to_replay_latency", {
    replay_job_id: replayJobId,
    requested_by: requestedBy,
    status_viewed_at: statusViewAtIso,
    replay_requested_at: replayRequestedAtIso,
  });
}
