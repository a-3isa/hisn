type MetricValue = string | number | boolean | null | undefined;

export interface MetricFields {
  [key: string]: MetricValue;
}

export function emitReviveMetric(name: string, fields: MetricFields = {}): void {
  const payload = {
    metric: name,
    domain: "fcm-revive",
    at: new Date().toISOString(),
    fields,
  };
  // Structured logs are consumed by Cloud Logging metrics and SLO reports.
  console.log(JSON.stringify(payload));
}

export function emitReviveError(
  name: string,
  error: unknown,
  fields: MetricFields = {},
): void {
  const payload = {
    metric: name,
    domain: "fcm-revive",
    at: new Date().toISOString(),
    severity: "ERROR",
    fields,
    error:
      error instanceof Error ? {message: error.message, stack: error.stack} : {value: error},
  };
  console.error(JSON.stringify(payload));
}
