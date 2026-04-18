# Feature Specification: Admin Announcement Notifications

**Feature Branch**: `014-admin-announcements`  
**Created**: 2026-04-14  
**Status**: Draft  
**Input**: User description: "i want to add a firebase function for my announcement so that if i want to send any notification to the user i can do so, like if you like the app make a review or event or so"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Send Announcement to All Users (Priority: P1)

As the app owner/admin, I want to trigger a push notification broadcast to all app users so that I can communicate important announcements (e.g., "Love the app? Leave a review!", event reminders, or general news) without needing to contact each user individually.

**Why this priority**: This is the core capability of the feature — without it, nothing else matters. It enables direct communication with the entire user base.

**Independent Test**: Can be fully tested by triggering an announcement and verifying that all registered users receive the push notification with the correct content.

**Acceptance Scenarios**:

1. **Given** the admin wants to send a review request, **When** they trigger an announcement with a message and type, **Then** all users with notifications enabled receive the push notification within 2 minutes.
2. **Given** an announcement is triggered, **When** a user's device is offline, **Then** the notification is delivered when the device comes back online (within platform-standard delivery window).
3. **Given** an announcement is sent, **When** a user has disabled app notifications on their device, **Then** they do not receive the notification and no error is raised.

---

### User Story 2 - Categorized Announcement Types (Priority: P2)

As the app owner, I want to send different types of announcements (review request, event, general update) so that users can understand the intent of the notification at a glance.

**Why this priority**: Typed notifications improve user trust and click-through rate. Users are less likely to dismiss notifications when they understand what category they belong to.

**Independent Test**: Can be tested by sending each announcement type and verifying the notification title/body reflects the type correctly.

**Acceptance Scenarios**:

1. **Given** the admin selects "Review Request" type, **When** the notification is delivered, **Then** it displays a message encouraging users to rate/review the app.
2. **Given** the admin selects "Event" type with custom title and body, **When** the notification is delivered, **Then** users see the event details with appropriate labeling.
3. **Given** the admin selects "General Announcement" type, **When** the notification is delivered, **Then** users see the custom message without any category-specific framing.

---

### User Story 3 - Delivery Confirmation for Admin (Priority: P3)

As the app owner, I want to know that my announcement was successfully sent so that I have confidence the message reached users and I don't accidentally re-send duplicates.

**Why this priority**: Basic operational feedback prevents re-sending duplicate notifications and builds admin confidence in the system.

**Independent Test**: Can be tested by triggering an announcement and verifying a success/failure status is returned or logged.

**Acceptance Scenarios**:

1. **Given** an announcement is triggered successfully, **When** the broadcast completes, **Then** a success confirmation is recorded (log entry with timestamp and estimated recipient count).
2. **Given** the announcement fails to send (e.g., due to a configuration error), **When** the failure occurs, **Then** an error is logged with enough detail to diagnose the issue.

---

### Edge Cases

- What happens when there are no registered users with valid notification tokens? The system should complete without error and log zero recipients.
- What happens if an announcement is triggered with an empty message body? The system should reject the request and return a clear validation error.
- What happens when a user uninstalls the app? Their token becomes invalid; the system should handle stale tokens gracefully without failing the entire broadcast.
- What happens if multiple announcements are triggered in rapid succession? The system enforces a 24-hour cooldown — a second broadcast attempt within that window is rejected with a clear error; the triggering document is marked as rejected in the log.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST allow the app owner to trigger a push notification broadcast to all users from a server-side trigger (no in-app UI required for the initial version).
- **FR-002**: The system MUST support at least three announcement types: Review Request, Event, and General Announcement.
- **FR-003**: Each announcement MUST include a customizable title and body text provided by the admin at trigger time, plus an optional deep link URL; when a deep link is provided, tapping the notification navigates the user to that destination; when absent, tapping opens the app home screen.
- **FR-004**: The system MUST deliver notifications to all users who have enabled push notifications on their devices.
- **FR-005**: The system MUST gracefully skip users with invalid or expired notification tokens without failing the entire broadcast.
- **FR-006**: The system MUST log each announcement broadcast attempt with timestamp, type, and outcome (success/failure).
- **FR-007**: The system MUST validate that announcement title and body are non-empty before dispatching; invalid requests must be rejected with a clear error.
- **FR-008**: Announcements MUST be triggerable without requiring a code deployment — the admin triggers a broadcast by writing a document to a secured collection; only users with valid admin credentials can perform this write.
- **FR-009**: The system MUST reject broadcast attempts from unauthorized callers; only writes to the designated secured collection by authorized credentials are processed.
- **FR-010**: The system MUST enforce a maximum of one broadcast announcement per 24-hour period; attempts that exceed this limit MUST be rejected and logged as rate-limited.

### Key Entities

- **Announcement**: A broadcast message with a type (review/event/general), title, body, optional deep link URL, and timestamp. Tracks dispatch outcome.
- **User Notification Token**: A device-level registration that allows a specific user's device to receive push notifications. Tokens can expire or become invalid.
- **Broadcast Log**: A record of each announcement sent, including trigger time, content snapshot, and success/failure status.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Broadcast dispatch to FCM completes within 30 seconds of document creation (measured by `processedAt - createdAt` in the Broadcast Log). Device delivery is best-effort per FCM platform SLA.
- **SC-002**: The admin can trigger a new announcement in under 1 minute (from decision to dispatch).
- **SC-003**: Zero FCM API errors occur for valid topic broadcast attempts — no dispatch failures are recorded in the Broadcast Log. Stale/invalid tokens are handled silently by FCM topic messaging (no per-device delivery receipts exist).
- **SC-004**: Every announcement attempt produces a logged record; zero silent failures occur.
- **SC-005**: Review request announcements result in a measurable increase in app store review submissions (baseline to be established after first campaign).

## Clarifications

### Session 2026-04-14

- Q: How should the system verify that only the admin can trigger broadcasts? → A: Firestore document write triggers the function — writing to a secured Firestore collection (protected by Firebase Security Rules requiring admin credentials) serves as implicit authorization; the Cloud Function runs in a trusted server environment and does not need a separate auth layer.
- Q: How will the admin create the Firestore document that triggers an announcement? → A: Firebase Console directly — the admin manually adds a document in the Firestore UI; no additional admin UI needs to be built as part of this feature.
- Q: Should the system enforce a maximum frequency for sending broadcast announcements? → A: Max 1 per day — the system rejects a second broadcast if one was already sent within the past 24 hours.
- Q: When a user taps a broadcast notification, where should it take them? → A: Admin provides an optional deep link when composing the announcement; if no deep link is provided, tapping opens the app home screen.
- Q: Should users have an in-app option to opt out of broadcast announcements independently of other notification types? → A: No in-app opt-out for v1 — OS-level notification permission is the only control; an in-app opt-out is explicitly deferred to a future version.

## Assumptions

- The app already collects and stores user device notification tokens as part of existing notification infrastructure.
- The admin trigger mechanism requires no dedicated UI — the admin uses the Firebase Console to write a document to the secured collection, which triggers the broadcast function.
- Notification delivery is best-effort (as is standard with mobile push); guaranteed delivery is not required.
- All users are treated equally — no user segmentation or targeting by cohort is needed for the initial version.
- The app owner is the sole administrator; multi-admin access control is out of scope.
- Users who have not granted notification permissions are silently excluded from broadcasts — this is expected behavior, not a failure.
- There is no in-app opt-out for broadcast announcements in v1; OS-level notification permission is the only user control. An in-app opt-out is deferred to a future version.
