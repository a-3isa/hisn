# Feature Specification: FCM Revive Reliability

**Feature Branch**: `[001-fcm-revive-reliability]`  
**Created**: 2026-02-23  
**Status**: Draft  
**Input**: User description: "i want to ensure that fcm revive feature is working fine and reialable even if you will make redundency but ensure it always working"

## Clarifications

### Session 2026-02-23

- Q: What delivery guarantee should recovery prioritize during uncertain delivery states? -> A: Balanced reliability with strict deduplication (Option C).
- Q: What should trigger revive activation? -> A: FCM signals plus app-level delivery-failure thresholds (Option B).
- Q: Which notifications should be revive-eligible? -> A: Policy-based eligibility per notification category, with critical always included (Option D).
- Q: How sensitive should revive activation be? -> A: Activate on either trigger signal with a short sustained window before full revive mode (Option C).
- Q: What is the required backlog recovery time after service restoration? -> A: Recover valid backlog within 60 minutes (Option C).
- Q: What concrete trigger and retry policy values should be enforced? -> A: Enter revive mode after 30 consecutive seconds of either trigger signal; treat 3 consecutive failures within 5 minutes as app-level threshold; retry at 15s, 60s, 180s, 600s, then every 15 minutes up to 24 attempts.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Automatic Recovery of Failed Delivery (Priority: P1)

As a notification recipient, I need critical notifications to still arrive when delivery is briefly disrupted, so I do not miss important events.

**Why this priority**: Core feature value is continuity of delivery during interruption; without this, the revive feature fails its main purpose.

**Independent Test**: Can be fully tested by simulating a temporary delivery disruption for eligible notifications and confirming automatic recovery without manual intervention.

**Acceptance Scenarios**:

1. **Given** an eligible notification is queued for a recipient, **When** the first delivery attempt fails due to a temporary issue, **Then** the notification enters recovery and is retried automatically until delivered or retry limits are reached.
2. **Given** delivery is temporarily unavailable and later restored, **When** pending notifications are still within validity, **Then** they are delivered automatically without support-team action.

---

### User Story 2 - Redundant Delivery Continuity (Priority: P2)

As a notification recipient, I need message delivery to continue even if one delivery route is down, so service remains reliable during partial outages.

**Why this priority**: Redundancy reduces outage impact and increases reliability for critical notifications.

**Independent Test**: Can be fully tested by taking one delivery route out of service while sending eligible notifications and confirming successful delivery through an alternate route.

**Acceptance Scenarios**:

1. **Given** a revive-eligible notification is ready to send, **When** the primary route is unavailable, **Then** the system attempts delivery through a backup route within the allowed delivery window.
2. **Given** a notification is retried across routes, **When** delivery succeeds once, **Then** additional duplicate deliveries to the same recipient are prevented.

---

### User Story 3 - Operational Control for Unrecovered Failures (Priority: P3)

As a support operator, I need clear visibility into unrecovered notification failures and a safe replay option, so unresolved recipients can be recovered quickly.

**Why this priority**: Some failures will remain unresolved automatically; operations need controlled recovery to protect user trust.

**Independent Test**: Can be fully tested by forcing permanent failures, reviewing status visibility, and replaying eligible failed notifications.

**Acceptance Scenarios**:

1. **Given** a notification cannot be delivered after automated recovery attempts, **When** support reviews delivery status, **Then** the failure reason and affected recipients are visible.
2. **Given** failed notifications are still valid, **When** support triggers replay, **Then** replay executes safely without duplicate delivery to already-successful recipients.

---

### Edge Cases

- Recipient endpoint becomes invalid or unsubscribed between initial attempt and retry.
- Recovery is triggered multiple times for the same notification due to concurrent failure signals.
- Provider and app-level signals flap rapidly; revive mode must not oscillate on and off.
- A long outage exceeds notification validity, making delayed delivery no longer useful.
- A recipient reinstalls the app and endpoint identity changes while recovery is in progress.
- Backlogged notifications recover after outage; outdated notifications must not be delivered as if current.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: System MUST detect delivery interruptions that affect eligible notifications using provider outage signals and app-level delivery-failure thresholds from both Android and iOS signal sources, and enter full revive mode when either trigger condition remains active for at least 30 consecutive seconds, then move impacted notifications into a recovery state within 1 minute.
- **FR-002**: System MUST automatically retry failed notification deliveries using the recovery cadence 15 seconds, 60 seconds, 180 seconds, 600 seconds, then every 15 minutes (maximum 24 attempts per delivery record) until delivery succeeds, retry limits are exhausted, or notification validity expires.
- **FR-003**: System MUST support redundant delivery routing for revive-eligible notification categories so that delivery can continue when one route is unavailable.
- **FR-004**: System MUST enforce strict deduplication and prevent recipient-visible duplicate notifications caused by retries, route failover, or replay actions.
- **FR-005**: System MUST classify recipients as permanently undeliverable when any of the following occurs: endpoint status is invalid, endpoint is revoked/unsubscribed, or a permanent provider failure class is returned (`invalid-recipient`, `unregistered-recipient`, or `blocked-recipient`); then stop retries and record a clear failure reason.
- **FR-006**: System MUST ensure each retry/replay uses the recipient's latest active notification endpoint.
- **FR-007**: System MUST enforce notification validity windows and prevent stale notifications from being delivered after expiration.
- **FR-008**: System MUST provide support operators with status views for delivered, recovering, failed, and expired notifications.
- **FR-009**: System MUST allow authorized support operators to replay eligible failed notifications in bulk and for a specifically selected individual recipient.
- **FR-010**: System MUST maintain an auditable history of delivery attempts, recovery actions, and final outcomes for each notification.
- **FR-011**: System MUST apply revive eligibility by notification category policy, where critical notifications are always revive-eligible.
- **FR-012**: System MUST recover queued valid revive-eligible backlog notifications within the SC-006 recovery objective (60 minutes after service restoration), and treat SC-006 monthly aggregates as the acceptance measurement for this requirement.
- **FR-013**: System MUST compute and store monthly SLO aggregates for SC-001, SC-002, SC-003, SC-004, SC-005, and SC-006 so results are verifiable from operational records.
- **FR-014**: System MUST record and retain verification timestamps needed for SC-003 and SC-005, including (a) first qualifying transient failure to recovery-entry timing and (b) support-status-visibility to replay-request timing per incident.

### Key Entities *(include if feature involves data)*

- **Notification Delivery Record**: A single notification intended for a recipient, including priority, validity window, and current delivery state.
- **Recipient Endpoint**: The currently valid destination identity for a recipient to receive notifications.
- **Recovery Policy**: Rules defining retry timing, retry limits, failover eligibility, and expiration behavior.
- **Delivery Attempt Log**: Timestamped history of each send/retry/failover/replay attempt, result, and reason.
- **Recovery Incident**: Grouped view of affected notifications during an interruption, used for monitoring and operational follow-up.

## Assumptions

- This feature applies to recipients who already opted in to receive push notifications.
- Critical notifications are identified by existing product priority rules and are always included in revive eligibility.
- Notification category policies are defined and available at send time.
- Notification validity windows are already defined by business policy and available at send time.
- Authorized support operators and role controls already exist.
- Android and iOS clients can both emit app-level health/failure signals used by revive triggers.

## Scope Boundaries

- In scope: automated recovery, redundant routing, replay controls, and delivery-status visibility for push notifications.
- Out of scope: changes to notification content authoring, non-push channels, and recipient preference management.

## Dependencies

- Existing notification prioritization and validity policies.
- Existing recipient opt-in records and endpoint lifecycle updates.
- Existing support operator identity and authorization controls.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: At least 99.5% of critical notifications are successfully delivered within 2 minutes during normal operations each calendar month.
- **SC-002**: During single-route delivery outages, at least 98% of critical notifications within validity are delivered within 10 minutes each calendar month.
- **SC-003**: 100% of transient delivery failures for eligible notifications enter automated recovery within 1 minute.
- **SC-004**: Recipient-visible duplicate notification rate caused by retry/failover/replay remains below 0.1% of delivered notifications each calendar month.
- **SC-005**: Support can identify failed recipients and trigger replay for affected valid notifications within 5 minutes for at least 95% of recovery incidents.
- **SC-006**: After service restoration from a delivery outage, at least 99% of queued valid revive-eligible notifications are delivered within 60 minutes each calendar month.

