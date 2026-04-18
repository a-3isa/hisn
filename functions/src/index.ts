import * as admin from "firebase-admin";
import * as functions from "firebase-functions";
import {
  HttpError,
  ReviveRepository,
  emitReviveError,
  emitReviveMetric,
  handleCreateReplay,
  handleGetIncident,
  handleGetReplay,
  handleListIncidentDeliveries,
  ingestReviveSignal,
  processIncidentBacklog,
  requireSignalSenderAuth,
  requireSupportOperatorAuth,
  runMonthlySloAggregation,
  sendApiError,
  toHttpError,
} from "./revive";

admin.initializeApp();
admin.firestore().settings({ignoreUndefinedProperties: true});

const HEALTH_CHECK_TOPIC = "health_check";
const reviveRepository = new ReviveRepository();

interface ReviveRouteMatch {
  type: "signals" | "incident" | "deliveries" | "replay_create" | "replay_get";
  incidentId?: string;
  replayJobId?: string;
}

function buildHealthCheckMessage(timestamp: number): admin.messaging.Message {
  return {
    data: {
      type: "health_check",
      timestamp: timestamp.toString(),
      revive_source: "scheduled_health_check",
      revive_route: "primary",
    },
    topic: HEALTH_CHECK_TOPIC,
    android: {
      priority: "high",
      ttl: 60 * 60 * 1000,
      restrictedPackageName: "com.ahmed.hisn",
    },
    apns: {
      headers: {
        "apns-push-type": "background",
        "apns-priority": "5",
      },
      payload: {
        aps: {
          "content-available": 1,
        },
      },
    },
  };
}

function normalizePath(request: functions.https.Request): string {
  const rawPath = request.path || request.url.split("?")[0] || "/";
  const normalized = rawPath.replace(/\/+$/, "");
  return normalized.length > 0 ? normalized : "/";
}

function matchReviveRoute(request: functions.https.Request): ReviveRouteMatch | null {
  const path = normalizePath(request);
  const method = request.method.toUpperCase();

  if (method === "POST" && path === "/v1/revive/signals") {
    return {type: "signals"};
  }
  if (method === "POST" && path === "/v1/revive/replays") {
    return {type: "replay_create"};
  }

  const incidentMatch = path.match(/^\/v1\/revive\/incidents\/([A-Za-z0-9_-]+)$/);
  if (method === "GET" && incidentMatch) {
    return {type: "incident", incidentId: incidentMatch[1]};
  }

  const deliveriesMatch =
    path.match(/^\/v1\/revive\/incidents\/([A-Za-z0-9_-]+)\/deliveries$/);
  if (method === "GET" && deliveriesMatch) {
    return {type: "deliveries", incidentId: deliveriesMatch[1]};
  }

  const replayGetMatch = path.match(/^\/v1\/revive\/replays\/([A-Za-z0-9_-]+)$/);
  if (method === "GET" && replayGetMatch) {
    return {type: "replay_get", replayJobId: replayGetMatch[1]};
  }

  return null;
}

export const sendHealthCheck = functions.pubsub
  .schedule("every 1 hours")
  .timeZone("UTC")
  .onRun(async () => {
    const timestamp = Date.now();
    const message = buildHealthCheckMessage(timestamp);
    try {
      const messageId = await admin.messaging().send(message);
      emitReviveMetric("health_check.scheduled_send_success", {
        messageId,
        timestamp,
      });
      return {success: true, messageId, timestamp};
    } catch (error) {
      emitReviveError("health_check.scheduled_send_failure", error, {timestamp});
      return {success: false, error: error instanceof Error ? error.message : "unknown", timestamp};
    }
  });

export const healthCheckHttp = functions.https.onRequest(async (_request, response) => {
  const timestamp = Date.now();
  const message = buildHealthCheckMessage(timestamp);
  try {
    const messageId = await admin.messaging().send(message);
    emitReviveMetric("health_check.http_send_success", {messageId, timestamp});
    response.status(200).json({
      success: true,
      messageId,
      timestamp,
      message: "Health check sent successfully",
    });
  } catch (error) {
    emitReviveError("health_check.http_send_failure", error, {timestamp});
    response.status(500).json({
      success: false,
      error: error instanceof Error ? error.message : "Unknown error",
      timestamp,
    });
  }
});

export const reviveApi = functions.https.onRequest(async (request, response) => {
  if (request.method === "OPTIONS") {
    response.status(204).send("");
    return;
  }

  try {
    const route = matchReviveRoute(request);
    if (!route) {
      throw new HttpError(404, "not_found", "Route not found");
    }

    if (route.type === "signals") {
      const authContext = await requireSignalSenderAuth(request);
      const result = await ingestReviveSignal(reviveRepository, request.body);
      emitReviveMetric("revive.http.signals.accepted", {
        requestedBy: authContext.uid,
        incidentId: result.incidentId,
        status: result.status,
      });
      response.status(202).json(result);
      return;
    }

    const supportOperator = await requireSupportOperatorAuth(request);
    if (route.type === "incident") {
      await handleGetIncident(
        request,
        response,
        reviveRepository,
        supportOperator,
        route.incidentId as string,
      );
      return;
    }
    if (route.type === "deliveries") {
      await handleListIncidentDeliveries(
        request,
        response,
        reviveRepository,
        supportOperator,
        route.incidentId as string,
      );
      return;
    }
    if (route.type === "replay_create") {
      await handleCreateReplay(
        request,
        response,
        reviveRepository,
        supportOperator,
      );
      return;
    }
    if (route.type === "replay_get") {
      await handleGetReplay(
        request,
        response,
        reviveRepository,
        supportOperator,
        route.replayJobId as string,
      );
      return;
    }

    throw new HttpError(405, "method_not_allowed", "Method not allowed");
  } catch (error) {
    const httpError = toHttpError(error);
    emitReviveError("revive.http.error", error, {
      path: request.path,
      method: request.method,
      status: httpError.status,
      code: httpError.code,
    });
    sendApiError(response, httpError);
  }
});

export const reviveBacklogRecovery = functions.pubsub
  .schedule("every 5 minutes")
  .timeZone("UTC")
  .onRun(async () => {
    const openIncidents = await reviveRepository.listOpenIncidents(100);
    let processedCount = 0;
    for (const incident of openIncidents) {
      const result = await processIncidentBacklog(
        reviveRepository,
        incident.incident_id,
        500,
      );
      processedCount += result.processed;
    }

    emitReviveMetric("revive.backlog.recovery_tick", {
      openIncidents: openIncidents.length,
      processedCount,
    });
    return {
      openIncidents: openIncidents.length,
      processedCount,
    };
  });

export const reviveMonthlySloAggregation = functions.pubsub
  .schedule("0 0 1 * *")
  .timeZone("UTC")
  .onRun(async () => {
    const report = await runMonthlySloAggregation(reviveRepository, new Date());
    return {
      reportMonth: report.report_month,
      sampleSizes: report.sample_sizes,
    };
  });

// 014-admin-announcements: Firestore-triggered broadcast function
export {sendAnnouncement} from "./announcements";
