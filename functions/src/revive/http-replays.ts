import type {Request, Response} from "firebase-functions/v1";
import {loadReviveConfig} from "./config";
import {HttpError} from "./errors";
import {emitReviveMetric} from "./metrics";
import type {ReviveRepository} from "./repositories";
import {createAndRunReplayJob} from "./replay-service";
import type {ReplayJob, ReplayRequestBody, ReviveAuthContext} from "./types";

function assertValidIdentifier(value: string, fieldName: string): void {
  if (!value || !/^[A-Za-z0-9_-]{3,}$/.test(value)) {
    throw new HttpError(400, "invalid_request", `${fieldName} is invalid`);
  }
}

function toReplayJobApi(job: ReplayJob): Record<string, unknown> {
  return {
    replayJobId: job.replay_job_id,
    status: job.status,
    targetCount: job.target_count,
    processedCount: job.processed_count,
    deliveredCount: job.delivered_count,
    requestedAt: job.requested_at.toDate().toISOString(),
    completedAt: job.completed_at?.toDate().toISOString() || null,
  };
}

function parseReplayRequestBody(body: unknown): ReplayRequestBody {
  if (!body || typeof body !== "object") {
    throw new HttpError(400, "invalid_payload", "Body must be a JSON object");
  }
  const payload = body as Record<string, unknown>;
  if (typeof payload.requestedBy !== "string" || payload.requestedBy.trim().length === 0) {
    throw new HttpError(400, "invalid_payload", "requestedBy is required");
  }
  if (!payload.selection || typeof payload.selection !== "object") {
    throw new HttpError(400, "invalid_payload", "selection is required");
  }

  const config = loadReviveConfig();
  const selection = payload.selection as Record<string, unknown>;
  if (selection.maxRecipients !== undefined) {
    const maxRecipients = Number(selection.maxRecipients);
    if (!Number.isInteger(maxRecipients) || maxRecipients < 1 ||
      maxRecipients > config.replayMaxRecipients) {
      throw new HttpError(
        400,
        "invalid_payload",
        `selection.maxRecipients must be between 1 and ${config.replayMaxRecipients}`,
      );
    }
  }

  if (selection.recipientIds !== undefined) {
    if (!Array.isArray(selection.recipientIds) || selection.recipientIds.length === 0) {
      throw new HttpError(
        400,
        "invalid_payload",
        "selection.recipientIds must be a non-empty array when provided",
      );
    }
    if (selection.recipientIds.length > config.replayMaxRecipients) {
      throw new HttpError(
        400,
        "invalid_payload",
        `selection.recipientIds exceeds ${config.replayMaxRecipients}`,
      );
    }
  }

  const selectionPayload = payload.selection as Record<string, unknown>;
  const states = Array.isArray(selectionPayload.states) ?
    selectionPayload.states
      .filter((item): item is string => typeof item === "string")
      .filter((item) => item === "failed" || item === "recovering") :
    [];

  const recipientIds = Array.isArray(selectionPayload.recipientIds) ?
    selectionPayload.recipientIds.filter((item): item is string => typeof item === "string") :
    undefined;
  const categories = Array.isArray(selectionPayload.categories) ?
    selectionPayload.categories.filter((item): item is string => typeof item === "string") :
    undefined;
  const onlyUnexpired = typeof selectionPayload.onlyUnexpired === "boolean" ?
    selectionPayload.onlyUnexpired :
    undefined;
  const maxRecipients =
    typeof selectionPayload.maxRecipients === "number" ? selectionPayload.maxRecipients : undefined;

  return {
    requestedBy: payload.requestedBy.trim(),
    incidentId: typeof payload.incidentId === "string" ? payload.incidentId : undefined,
    statusViewedAt:
      typeof payload.statusViewedAt === "string" ? payload.statusViewedAt : undefined,
    selection: {
      recipientIds,
      categories,
      states: states as Array<"failed" | "recovering">,
      onlyUnexpired,
      maxRecipients,
    },
  };
}

export async function handleCreateReplay(
  request: Request,
  response: Response,
  repository: ReviveRepository,
  authContext: ReviveAuthContext,
): Promise<void> {
  const requestBody = parseReplayRequestBody(request.body);
  const replayJob = await createAndRunReplayJob(repository, requestBody, authContext.uid);
  emitReviveMetric("revive.http.replay_created", {
    replayJobId: replayJob.replay_job_id,
    requestedBy: authContext.uid,
    status: replayJob.status,
    targetCount: replayJob.target_count,
  });
  response.status(202).json(toReplayJobApi(replayJob));
}

export async function handleGetReplay(
  request: Request,
  response: Response,
  repository: ReviveRepository,
  authContext: ReviveAuthContext,
  replayJobId: string,
): Promise<void> {
  assertValidIdentifier(replayJobId, "replayJobId");
  const replayJob = await repository.getReplayJob(replayJobId);
  if (!replayJob) {
    throw new HttpError(404, "not_found", "Replay job not found", {replayJobId});
  }
  emitReviveMetric("revive.http.replay_read", {
    replayJobId,
    requestedBy: authContext.uid,
    status: replayJob.status,
  });
  response.status(200).json(toReplayJobApi(replayJob));
}
