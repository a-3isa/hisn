# Feature Specification: Crashlytics Full-Coverage Audit & Fix

**Feature Branch**: `013-crashlytics-audit`
**Created**: 2026-04-02
**Status**: Draft
**Input**: User description: "Audit and fix Firebase Crashlytics coverage for maximum bug detection in Flutter iOS app"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Global Dart Error Capture (Priority: P1)

The engineering team needs every unhandled Flutter and Dart error — whether it occurs in the UI layer, an async callback, or the top-level zone — to be automatically recorded in the crash monitoring system, so that production crashes are never silently dropped.

**Why this priority**: Without a complete global error hook, entire categories of production crashes are invisible. This is the foundation all other improvements depend on.

**Independent Test**: Can be fully tested by triggering known crash paths (unhandled async throw, widget build error, platform error) in a release build and confirming all three appear in the crash dashboard within the next session upload.

**Acceptance Scenarios**:

1. **Given** the app is running in production, **When** an unhandled Flutter widget error occurs, **Then** the full error and stack trace appears as a fatal event in the crash dashboard within the next session upload.
2. **Given** the app is running in production, **When** an async Dart error escapes all try/catch blocks, **Then** the error is captured and reported as a fatal event.
3. **Given** the app is running in production, **When** a platform-level error propagates to the application layer, **Then** it is forwarded to the crash monitoring system with its original stack trace.
4. **Given** the app is running in debug mode, **When** the same errors occur, **Then** crash collection is disabled and errors surface normally in the developer console without polluting production data.

---

### User Story 2 - Non-Fatal Handled Exception Reporting (Priority: P2)

When the engineering team investigates a production issue, they need visibility into caught exceptions (API failures, parse errors, storage errors) that were previously swallowed or only printed to a local log, so that recurring non-fatal failures can be detected and triaged before they escalate to full crashes.

**Why this priority**: Silent failures are the hardest bugs to find. Many high-impact issues manifest only as repeated non-fatal exceptions before causing visible crashes. Capturing them early dramatically reduces investigation time.

**Independent Test**: Can be tested by deliberately triggering a network failure or a malformed API response in a release build and confirming a non-fatal event with correct context appears in the crash dashboard.

**Acceptance Scenarios**:

1. **Given** the app makes a network request that fails, **When** the failure is caught internally, **Then** a non-fatal event is recorded with the operation context, error type, and relevant status information.
2. **Given** the app attempts to parse data and fails, **When** the parse exception is caught, **Then** a non-fatal event is recorded with enough context (data source, operation name) to reproduce the issue.
3. **Given** a background task fails silently, **When** the failure occurs, **Then** a non-fatal event is recorded so the failure is discoverable without user reports.
4. **Given** an expected user-facing validation error occurs (e.g., empty form field), **When** that error is caught, **Then** it is NOT reported to the crash monitoring system to avoid noise.

---

### User Story 3 - Diagnostic Context & Breadcrumbs (Priority: P3)

When the engineering team reviews a crash report, they need enough contextual information (breadcrumb logs, app state keys, user journey markers) attached to the report so they can reproduce and fix the issue without guessing what the user was doing.

**Why this priority**: A crash report without context is nearly useless for complex bugs. Breadcrumbs and state keys reduce mean-time-to-resolution significantly.

**Independent Test**: Can be tested by navigating through a critical flow (content loading → background sync → notification), triggering a crash, and confirming the report contains breadcrumbs showing the navigation path and relevant state keys.

**Acceptance Scenarios**:

1. **Given** a crash occurs during a content-loading flow, **When** the report is reviewed in the crash dashboard, **Then** the report includes breadcrumb entries showing the sequence of operations leading to the crash.
2. **Given** a crash occurs after an API call, **When** the report is reviewed, **Then** the report includes a context key indicating which operation was in progress and its last known status.
3. **Given** a crash occurs in a background or notification-handling flow, **When** the report is reviewed, **Then** the report includes keys identifying the task type and its entry state.
4. **Given** breadcrumb logging is added across many flows, **When** no crash occurs during normal usage, **Then** no noticeable performance degradation or reporting quota spam is observed.

---

### User Story 4 - iOS Native Crash Capture Verification (Priority: P2)

The engineering team needs to confirm that iOS-native crashes (including those originating outside the Dart layer) are reliably captured and displayed with human-readable stack traces, so that native-layer failures are not invisible in the crash dashboard.

**Why this priority**: The app runs both Dart and native iOS code. Native crashes that are not configured correctly will appear as unreadable memory addresses or go unreported entirely, hiding a whole class of real issues.

**Independent Test**: Can be tested by confirming a release iOS build produces symbolicated (human-readable) native crash reports in the dashboard and that the build pipeline uploads debug symbols automatically.

**Acceptance Scenarios**:

1. **Given** a release iOS build is produced, **When** a native crash occurs, **Then** the crash appears in the dashboard with a symbolicated stack trace (human-readable function names and line numbers).
2. **Given** the build pipeline produces a release build, **When** the build completes, **Then** debug symbol files are uploaded to the crash monitoring service automatically without manual intervention.
3. **Given** the native app entry point is configured, **When** the app starts, **Then** the crash monitoring native signal handlers are installed before any application code runs.

---

### Edge Cases

- What happens when the crash monitoring service itself fails to initialize (e.g., missing configuration file)?
- How does the system handle errors that occur before crash monitoring finishes initializing at startup?
- What happens when a non-fatal error occurs at very high frequency (e.g., every few seconds)? Is there rate-limiting?
- How are errors in background isolates or compute callbacks handled — are they captured or silently lost?
- What happens when the device has no internet connection and crash reports are queued locally?
- How does error behavior differ between `kDebugMode` true and false builds?

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The app MUST capture all unhandled Flutter framework errors in production builds and report them as fatal events to the crash monitoring system.
- **FR-002**: The app MUST capture all unhandled asynchronous Dart errors (those that escape all try/catch and zone boundaries) and report them as fatal events in production builds.
- **FR-003**: The app MUST capture platform-level errors propagated to the application layer and forward them to the crash monitoring system.
- **FR-004**: Crash monitoring collection MUST be disabled automatically in debug builds to prevent pollution of production data.
- **FR-005**: Every service-layer and repository-layer catch block that currently only prints or locally logs an exception MUST be updated to report the exception as a non-fatal event with relevant contextual metadata.
- **FR-006**: Non-fatal event reports MUST include metadata sufficient to identify the operation, data source, and error type without requiring additional log investigation.
- **FR-007**: Expected user-facing validation errors and intentional error states MUST NOT be reported as non-fatal events.
- **FR-008**: Critical application flows — including content loading, background tasks, notification handling, local storage operations, and API calls — MUST emit breadcrumb log entries that appear in crash reports.
- **FR-009**: Critical application state at the point of a crash (current screen, last operation attempted, relevant identifiers) MUST be attached to reports as custom key-value pairs.
- **FR-010**: iOS release builds MUST include a build step that uploads debug symbol files so that native crash stack traces are human-readable in the crash dashboard.
- **FR-011**: The iOS native app entry point MUST be configured to allow the crash monitoring SDK to install its native signal handlers before any application code runs.
- **FR-012**: Background task failures and errors originating in isolated execution contexts MUST be surfaced to the crash monitoring system rather than silently dropped.
- **FR-013**: The global error handling setup MUST be fully initialized before any application code runs, with no startup window where errors can escape unrecorded.

### Key Entities

- **CrashReport**: A fatal event recorded when the app terminates unexpectedly; includes stack trace, breadcrumbs, custom keys, and device state at time of crash.
- **NonFatalEvent**: A recorded exception that did not terminate the app; includes error type, message, stack trace, and contextual metadata set at the catch site.
- **Breadcrumb**: A timestamped log entry describing a significant action or state change, automatically attached to the next crash or non-fatal report generated in that session.
- **CustomKey**: A runtime-set key-value pair providing snapshot context about app state (e.g., current screen, last API endpoint called, feature flag status).
- **DebugSymbols**: Platform-specific symbol files produced during the build process and uploaded to the crash monitoring service, enabling human-readable native stack traces.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of unhandled Flutter and Dart errors in production builds appear in the crash dashboard — verified by triggering known crash scenarios and confirming all are recorded.
- **SC-002**: At least 80% of catch blocks in service and repository layers that previously only printed errors now report non-fatal events with contextual metadata attached.
- **SC-003**: Every crash report for critical flows (content loading, API calls, background tasks, notifications) contains at least 3 breadcrumb entries describing the sequence of operations prior to the crash.
- **SC-004**: iOS release build crash reports display symbolicated (human-readable) stack traces rather than raw memory addresses, achieving 100% symbolication for first-party code.
- **SC-005**: Zero noise events are introduced from expected validation or user-error paths — the non-fatal event count for such categories remains at 0 after the changes.
- **SC-006**: Crash monitoring is fully active within the first operation at app startup — no errors can escape before instrumentation is initialized.
- **SC-007**: The engineering team can identify the root cause of a production crash using only the crash report (no additional logs required) for at least 90% of issues that have corresponding breadcrumbs and context keys.

## Assumptions

- The app currently has crash monitoring initialized but the global error handler wiring may be incomplete or missing coverage for some error categories.
- The crash monitoring dependency is already included in the project — no new external packages are required.
- The iOS project uses a standard Flutter runner/entry-point setup and the crash monitoring SDK is included via the Flutter plugin mechanism.
- Debug mode detection follows the standard language-level `kDebugMode` / `kReleaseMode` constants already in use elsewhere in the codebase.
- The CI/CD pipeline can be modified to include a debug symbol upload step for release builds.
- Non-fatal reporting changes are additive — existing app behavior and error recovery logic is preserved unchanged.
- Background tasks, notifications, and service layers exist in the codebase and have catch blocks that currently only print errors to a local console.
- No custom logging framework needs to be integrated; the crash monitoring SDK's own log/key APIs are used directly.

## Dependencies

- Firebase project configured with iOS app (configuration file present and valid).
- Crash monitoring SDK enabled for the Firebase project.
- iOS build infrastructure capable of producing and uploading debug symbol files.
- Access to the CI/CD pipeline configuration to add symbol upload steps.
