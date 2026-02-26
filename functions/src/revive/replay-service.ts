import {Timestamp} from "firebase-admin/firestore";
import {
  writeReplayExecutionLatencyAudit,
  writeReplayJobAudit,
  writeReplayRequestedAudit,
} from "./audit-log";
import {loadReviveConfig} from "./config";
import {HttpError} from "./errors";
import {emitReviveMetric} from "./metrics";
import type {ReviveRepository} from "./repositories";
import {executeRecoveryAttempt} from "./retry-engine";
import type {ReplayJob, ReplayRequestBody, ReplaySelection} from "./types";

function normalizeSelection(selection: ReplaySelection | undefined): ReplaySelection {
  if (!selection) {
    throw new HttpError(400, "invalid_payload", "selection is required");
  }
  if (!Array.isArray(selection.states) || selection.states.length === 0) {
    throw new HttpError(400, "invalid_payload", "selection.states is required");
  }

  const uniqueStates = Array.from(new Set(selection.states));
  uniqueStates.forEach((state) => {
    if (state !== "failed" && state !== "recovering") {
      throw new HttpError(400, "invalid_payload", "selection.states must be failed/recovering");
    }
  });

  return {
    ...selection,
    states: uniqueStates,
    onlyUnexpired: selection.onlyUnexpired !== false,
  };
}

function buildReplayJob(
  repository: ReviveRepository,
  requestedBy: string,
  incidentId: string | undefined,
  selection: ReplaySelection,
  targetCount: number,
): ReplayJob {
  return {
    replay_job_id: repository.newId("replay"),
    requested_by: requestedBy,
    requested_at: Timestamp.now(),
    incident_id: incidentId,
    selection_filter: selection,
    target_count: targetCount,
    processed_count: 0,
    delivered_count: 0,
    status: "requested",
    failed_count: 0,
    skipped_count: 0,
  };
}

export async function createAndRunReplayJob(
  repository: ReviveRepository,
  requestBody: ReplayRequestBody,
  requestedByUid: string,
): Promise<ReplayJob> {
  const config = loadReviveConfig();
  const selection = normalizeSelection(requestBody.selection);
  const maxRecipients = Math.max(
    1,
    Math.min(selection.maxRecipients || config.replayMaxRecipients, config.replayMaxRecipients),
  );
  selection.maxRecipients = maxRecipients;

  if (selection.recipientIds && selection.recipientIds.length > config.replayMaxRecipients) {
    throw new HttpError(
      400,
      "invalid_payload",
      "selection.recipientIds exceeds max replay recipient cap",
      {max: config.replayMaxRecipients},
    );
  }

  const requestedBy = (requestBody.requestedBy || requestedByUid).trim();
  if (!requestedBy) {
    throw new HttpError(400, "invalid_payload", "requestedBy is required");
  }

  await writeReplayRequestedAudit(
    repository,
    requestedBy,
    requestBody.incidentId,
    selection,
  );

  const candidates = await repository.listReplayCandidates(selection, requestBody.incidentId);
  const replayJob = buildReplayJob(
    repository,
    requestedBy,
    requestBody.incidentId,
    selection,
    candidates.length,
  );
  await repository.createReplayJob(replayJob);

  let processedCount = 0;
  let deliveredCount = 0;
  let failedCount = 0;
  let skippedCount = 0;

  await repository.updateReplayJob(replayJob.replay_job_id, {status: "running"});

  for (const record of candidates) {
    if (record.state === "delivered" || record.state === "expired") {
      skippedCount += 1;
      continue;
    }

    const updated = await executeRecoveryAttempt(repository, record, "replay");
    processedCount += 1;
    if (updated.state === "delivered") {
      deliveredCount += 1;
    } else if (updated.state === "failed" || updated.state === "expired") {
      failedCount += 1;
    } else {
      skippedCount += 1;
    }
  }

  const finalStatus =
    failedCount === 0 ? "completed" :
    deliveredCount > 0 ? "partially_completed" :
    "failed";
  const completedAt = Timestamp.now();

  const updatedReplayJob = await repository.updateReplayJob(replayJob.replay_job_id, {
    status: finalStatus,
    processed_count: processedCount,
    delivered_count: deliveredCount,
    failed_count: failedCount,
    skipped_count: skippedCount,
    completed_at: completedAt,
  });

  if (!updatedReplayJob) {
    throw new HttpError(500, "internal_error", "Replay job disappeared during processing");
  }

  if (requestBody.statusViewedAt) {
    await writeReplayExecutionLatencyAudit(
      repository,
      updatedReplayJob.replay_job_id,
      requestedBy,
      requestBody.statusViewedAt,
      updatedReplayJob.requested_at.toDate().toISOString(),
    );
  }

  await writeReplayJobAudit(repository, updatedReplayJob);
  emitReviveMetric("revive.replay.completed", {
    replayJobId: updatedReplayJob.replay_job_id,
    status: updatedReplayJob.status,
    targetCount: updatedReplayJob.target_count,
    processedCount: updatedReplayJob.processed_count,
    deliveredCount: updatedReplayJob.delivered_count,
    failedCount: updatedReplayJob.failed_count,
    skippedCount: updatedReplayJob.skipped_count,
  });

  return updatedReplayJob;
}
