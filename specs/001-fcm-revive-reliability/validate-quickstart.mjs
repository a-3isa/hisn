/* eslint-disable no-console */
const projectId = "hisn-5b20c";
const baseUrl = `http://127.0.0.1:5001/${projectId}/us-central1/reviveApi`;

function tryParseJson(text) {
  if (!text) return null;
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

async function request(path, options = {}) {
  const response = await fetch(`${baseUrl}${path}`, options);
  const text = await response.text();
  return {
    status: response.status,
    body: tryParseJson(text) ?? text,
  };
}

function assertStatus(actual, expected, label) {
  if (actual !== expected) {
    throw new Error(`${label} expected status ${expected}, got ${actual}`);
  }
}

async function main() {
  const now = new Date().toISOString();
  const headersSignal = {
    "Content-Type": "application/json",
    "x-revive-local-role": "service_monitor",
  };
  const headersSupport = {
    "Content-Type": "application/json",
    "x-revive-local-role": "support_operator",
  };

  const signalPayload = {
    signalType: "provider_outage",
    observedAt: now,
    source: "quickstart_validation",
    sustainedWindowSeconds: 30,
  };

  const signalResult = await request("/v1/revive/signals", {
    method: "POST",
    headers: headersSignal,
    body: JSON.stringify(signalPayload),
  });
  assertStatus(signalResult.status, 202, "signal-ingest");
  const incidentId = signalResult.body?.incidentId;
  if (!incidentId) {
    throw new Error("signal-ingest missing incidentId in response");
  }

  const unauthorizedIncident = await request(`/v1/revive/incidents/${incidentId}`, {
    method: "GET",
  });
  assertStatus(unauthorizedIncident.status, 401, "incident-unauthorized");

  const incidentResult = await request(`/v1/revive/incidents/${incidentId}`, {
    method: "GET",
    headers: headersSupport,
  });
  assertStatus(incidentResult.status, 200, "incident-read");

  const deliveriesResult = await request(
    `/v1/revive/incidents/${incidentId}/deliveries?state=recovering&pageSize=100&onlyUnexpired=true`,
    {
      method: "GET",
      headers: headersSupport,
    },
  );
  assertStatus(deliveriesResult.status, 200, "deliveries-read");

  const replayPayload = {
    requestedBy: "support.validation",
    incidentId,
    statusViewedAt: now,
    selection: {
      states: ["failed"],
      onlyUnexpired: true,
      maxRecipients: 5000,
    },
  };
  const replayCreateResult = await request("/v1/revive/replays", {
    method: "POST",
    headers: headersSupport,
    body: JSON.stringify(replayPayload),
  });
  assertStatus(replayCreateResult.status, 202, "replay-create");
  const replayJobId = replayCreateResult.body?.replayJobId;
  if (!replayJobId) {
    throw new Error("replay-create missing replayJobId in response");
  }

  const replayGetResult = await request(`/v1/revive/replays/${replayJobId}`, {
    method: "GET",
    headers: headersSupport,
  });
  assertStatus(replayGetResult.status, 200, "replay-read");

  const singleReplayPayload = {
    requestedBy: "support.validation",
    incidentId,
    statusViewedAt: now,
    selection: {
      recipientIds: ["recipient-123"],
      states: ["failed"],
      onlyUnexpired: true,
      maxRecipients: 1,
    },
  };
  const singleReplayResult = await request("/v1/revive/replays", {
    method: "POST",
    headers: headersSupport,
    body: JSON.stringify(singleReplayPayload),
  });
  assertStatus(singleReplayResult.status, 202, "single-replay-create");

  const output = {
    timestamp: new Date().toISOString(),
    baseUrl,
    checks: {
      signalResult,
      unauthorizedIncident,
      incidentResult,
      deliveriesResult,
      replayCreateResult,
      replayGetResult,
      singleReplayResult,
    },
  };

  console.log(JSON.stringify(output, null, 2));
}

main().catch((error) => {
  console.error("VALIDATION_FAILED");
  console.error(error?.stack || error?.message || String(error));
  process.exitCode = 1;
});
