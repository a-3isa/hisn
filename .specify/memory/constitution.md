# Hisn Engineering Constitution

## Core Principles

### I. Specification-First Delivery (MUST)

- Every feature MUST maintain traceable alignment between `spec.md`, `plan.md`, and `tasks.md` before implementation begins.
- Functional and success requirements MUST be testable and measurable.
- User stories MUST remain independently implementable and independently verifiable.

### II. Reliability and Safety for Background Recovery (MUST)

- Any background revive/recovery flow MUST define trigger conditions, bounded retries, terminal failure behavior, and expiration handling.
- Notification-related delivery logic MUST enforce idempotency/duplicate suppression across retry, failover, and replay paths.
- Features that can affect user-visible delivery MUST include explicit outage and edge-case handling.

### III. Security and Operator Control (MUST)

- Privileged recovery actions (for example replay operations) MUST enforce explicit authorization checks.
- Privileged actions MUST produce auditable records containing actor identity, selection criteria, and outcome counts.
- API surfaces handling operational status or replay MUST reject unauthorized and invalid requests with explicit error outcomes.

### IV. Observability and Measurable Outcomes (MUST)

- Each feature MUST map operational signals to the success criteria it claims.
- Reliability features MUST emit structured metrics and logs for trigger latency, delivery outcomes, retry/failover behavior, and recovery completion.
- Any SLO/SLA claim MUST have a defined measurement and reporting method.

### V. Cross-Platform Consistency (MUST)

- When a feature is declared as Android+iOS scope, behavior-critical signal paths MUST be implemented for both platforms or explicitly scoped with documented rationale.
- Terminology for core entities and states MUST remain consistent across spec, plan, contracts, and tasks.
- Platform-specific deviations MUST be documented before implementation tasks are executed.

## Additional Constraints

- Existing repository architecture (Flutter app + native platform modules + Firebase Functions) is the default integration model unless a change is explicitly approved.
- Changes that introduce new external dependencies SHOULD include rationale in `plan.md`.
- Runtime behavior changes for background services MUST preserve backward compatibility unless migration steps are documented.

## Development Workflow and Quality Gates

- Pre-implementation gate: `spec.md`, `plan.md`, and `tasks.md` exist, and no unresolved CRITICAL analysis findings remain.
- Pre-merge gate: acceptance scenarios and quickstart verification steps are executed and results are recorded.
- If contracts are changed, matching implementation tasks and verification steps MUST be present in `tasks.md`.

## Governance

- This constitution supersedes conflicting process guidance for planning, task decomposition, and implementation readiness checks.
- Amendments require an explicit update proposal, impact summary, and project-owner approval.
- Version increments:
  - MAJOR for principle removals/redefinitions
  - MINOR for new principles/sections
  - PATCH for clarifications that do not change obligations

**Version**: 1.0.0 | **Ratified**: 2026-02-23 | **Last Amended**: 2026-02-23
