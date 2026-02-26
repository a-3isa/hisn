export const INCIDENT_STATUSES = [
  "detecting",
  "active",
  "stabilizing",
  "resolved",
] as const;

export type IncidentStatus = typeof INCIDENT_STATUSES[number];

export const SIGNAL_TYPES = [
  "provider_outage",
  "app_failure_threshold",
] as const;

export type SignalType = typeof SIGNAL_TYPES[number];

export const DELIVERY_STATES = [
  "queued",
  "recovering",
  "delivered",
  "failed",
  "expired",
] as const;

export type DeliveryState = typeof DELIVERY_STATES[number];

export const ATTEMPT_TYPES = [
  "initial",
  "retry",
  "failover",
  "replay",
] as const;

export type AttemptType = typeof ATTEMPT_TYPES[number];

export const DELIVERY_CHANNELS = [
  "primary",
  "backup",
] as const;

export type DeliveryChannel = typeof DELIVERY_CHANNELS[number];

export const ATTEMPT_OUTCOMES = [
  "success",
  "transient_failure",
  "permanent_failure",
  "dedup_suppressed",
] as const;

export type AttemptOutcome = typeof ATTEMPT_OUTCOMES[number];

export const RECIPIENT_ENDPOINT_STATUSES = [
  "active",
  "invalid",
  "revoked",
] as const;

export type RecipientEndpointStatus = typeof RECIPIENT_ENDPOINT_STATUSES[number];

export const REPLAY_STATUSES = [
  "requested",
  "running",
  "completed",
  "partially_completed",
  "failed",
] as const;

export type ReplayStatus = typeof REPLAY_STATUSES[number];

export interface ImpactScope {
  categories: string[];
  estimated_recipients: number;
}

export interface SourceObservation {
  first_observed_at: FirebaseFirestore.Timestamp;
  last_observed_at: FirebaseFirestore.Timestamp;
  consecutive_count: number;
  last_consecutive_failures?: number;
  last_failure_window_seconds?: number;
}

export interface RecoveryIncident {
  incident_id: string;
  status: IncidentStatus;
  trigger_sources: SignalType[];
  started_at: FirebaseFirestore.Timestamp;
  resolved_at?: FirebaseFirestore.Timestamp;
  sustained_window_seconds: number;
  impact_scope: ImpactScope;
  notes?: string;
  source_observations: Partial<Record<SignalType, SourceObservation>>;
  created_at: FirebaseFirestore.Timestamp;
  updated_at: FirebaseFirestore.Timestamp;
}

export type NotificationPriority = "critical" | "high" | "normal";

export interface NotificationDeliveryRecord {
  delivery_record_id: string;
  notification_id: string;
  recipient_id: string;
  category: string;
  priority: NotificationPriority;
  state: DeliveryState;
  valid_until: FirebaseFirestore.Timestamp;
  idempotency_key: string;
  latest_endpoint_revision: string;
  incident_id?: string;
  last_attempt_at?: FirebaseFirestore.Timestamp;
  first_recovering_at?: FirebaseFirestore.Timestamp;
  finalized_at?: FirebaseFirestore.Timestamp;
  failure_reason?: string;
  attempt_count: number;
  next_retry_at?: FirebaseFirestore.Timestamp;
  created_at: FirebaseFirestore.Timestamp;
  updated_at: FirebaseFirestore.Timestamp;
}

export interface DeliveryAttempt {
  attempt_id: string;
  delivery_record_id: string;
  attempt_type: AttemptType;
  channel: DeliveryChannel;
  started_at: FirebaseFirestore.Timestamp;
  completed_at?: FirebaseFirestore.Timestamp;
  outcome: AttemptOutcome;
  failure_reason?: string;
  endpoint_revision_used: string;
  message_id?: string;
}

export interface ReplaySelection {
  recipientIds?: string[];
  categories?: string[];
  states: Array<Extract<DeliveryState, "failed" | "recovering">>;
  onlyUnexpired?: boolean;
  maxRecipients?: number;
}

export interface ReplayJob {
  replay_job_id: string;
  requested_by: string;
  requested_at: FirebaseFirestore.Timestamp;
  incident_id?: string;
  selection_filter: ReplaySelection;
  target_count: number;
  processed_count: number;
  delivered_count: number;
  status: ReplayStatus;
  completed_at?: FirebaseFirestore.Timestamp;
  failed_count: number;
  skipped_count: number;
}

export interface RecipientEndpoint {
  recipient_id: string;
  endpoint_revision: string;
  endpoint_status: RecipientEndpointStatus;
  last_seen_at: FirebaseFirestore.Timestamp;
  platform: "android" | "ios";
  endpoint_token?: string;
  metadata?: Record<string, unknown>;
}

export interface SignalIngestRequest {
  signalType: SignalType;
  observedAt: string;
  source: string;
  sustainedWindowSeconds?: number;
  consecutiveFailures?: number;
  failureWindowSeconds?: number;
  metadata?: Record<string, unknown>;
}

export interface SignalIngestResponse {
  incidentId: string;
  status: Extract<IncidentStatus, "detecting" | "active">;
  acceptedAt: string;
}

export interface DeliveryListQuery {
  state?: DeliveryState;
  pageSize?: number;
  pageToken?: string;
}

export interface DeliveryListResult {
  items: NotificationDeliveryRecord[];
  nextPageToken: string | null;
}

export interface StatusQueryFilters {
  states?: DeliveryState[];
  categories?: string[];
  onlyUnexpired?: boolean;
}

export interface StatusQueryResult {
  incident_id: string;
  generated_at: string;
  counts: Record<DeliveryState, number>;
  items: NotificationDeliveryRecord[];
}

export interface SloAggregation {
  report_month: string;
  generated_at: FirebaseFirestore.Timestamp;
  sc_001_critical_under_2m_rate: number | null;
  sc_002_single_route_under_10m_rate: number | null;
  sc_003_recovery_entry_under_1m_rate: number | null;
  sc_004_duplicate_rate: number | null;
  sc_005_support_action_under_5m_rate: number | null;
  sc_006_backlog_recovery_under_60m_rate: number | null;
  sample_sizes: Record<string, number>;
}

export interface ReviveAuthContext {
  uid: string;
  email?: string;
  roles: string[];
}

export interface ApiErrorBody {
  error: string;
  message: string;
  details?: unknown;
}

export interface ReplayRequestBody {
  requestedBy: string;
  incidentId?: string;
  selection: ReplaySelection;
  statusViewedAt?: string;
}
