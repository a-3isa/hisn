# Feature Specification: Fix iOS Choose-Apps and Content Notification Behavior

**Feature Branch**: `003-ios-apps-notification-fix`  
**Created**: 2025-02-16  
**Status**: Draft  
**Input**: User description: "analyze the ios implementation because the choose apps logic isn't working and also the content notification isn't working the notification only appear when the user opens the app in testflight"

## Clarifications

### Session 2025-02-16

- Q: What should the choose-apps list control on iOS? → A: When the user opens a blocked app, a content notification is sent

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Choose Apps Selection Works on iOS (Priority: P1)

When the user configures which apps to monitor (blocked apps / choose apps) in settings, that selection must be respected on iOS. When the user opens an app from the blocked list, a content notification must be sent. The app must correctly read, persist, and apply the chosen app list so that this trigger works.

**Why this priority**: Without working choose-apps logic, users cannot configure which apps trigger interventions; core feature is broken on iOS.

**Independent Test**: Open settings, add apps to the blocked list. Open one of the blocked apps. A content notification should be sent. Remove an app from the list, open it again—no content notification should be sent. Selection must persist across app restarts.

**Acceptance Scenarios**:

1. **Given** the user has added apps to the blocked list, **When** the user opens one of those apps, **Then** a content notification is sent.
2. **Given** the user removes an app from the list, **When** settings are saved and the user opens that app, **Then** no content notification is sent for that app.
3. **Given** the user has configured the blocked list, **When** the app is backgrounded or closed and reopened, **Then** the selection is preserved and opening a blocked app still triggers a content notification.

---

### User Story 2 - Content Notifications Appear When App Is Backgrounded or Closed (Priority: P2)

When the app is in the background or not running, content notifications (Quran/Adhkar reminders) must still be delivered on schedule. The notification must appear without the user having to open the app first. On TestFlight and production, notifications must work when the app has been backgrounded or terminated.

**Why this priority**: If notifications only appear when the user opens the app, the feature provides no value—users expect reminders when they are *not* in the app.

**Independent Test**: Configure content notifications (if settings allow), background or force-close the app, wait for the configured interval. Notification should appear without opening the app. Repeat on TestFlight build.

**Acceptance Scenarios**:

1. **Given** content notifications are enabled and the interval has elapsed, **When** the app is in the background, **Then** a content notification appears without the user opening the app.
2. **Given** content notifications are enabled and the interval has elapsed, **When** the app has been terminated (force-closed), **Then** a content notification still appears on schedule.
3. **Given** a TestFlight build, **When** the app is backgrounded or terminated, **Then** content notifications behave the same as in development builds (no regression).

---

### Edge Cases

- When the device is in Low Power Mode or has restricted background activity, the system may delay or suppress notifications; the app must still attempt to schedule them and behave predictably when the system permits.
- When the user disables notifications in system settings, no app notification should be delivered; the app should not crash or misbehave.
- When the user has never granted notification permission, the app should prompt appropriately and handle denial gracefully without breaking choose-apps or other features.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The choose-apps (blocked) selection MUST be correctly read, persisted, and applied on iOS. When the user opens an app from the blocked list, a content notification MUST be sent.
- **FR-002**: Content notifications MUST be scheduled so that they can be delivered when the app is in the background or not running, not only when the app is open.
- **FR-003**: On TestFlight builds, choose-apps and content notification behavior MUST match the intended design (no TestFlight-specific regression).
- **FR-004**: When notification permission is denied or restricted by the system, the app MUST handle this without crashing and should inform the user or degrade gracefully.
- **FR-005**: Choose-apps and content notification flows MUST work on iOS 15+ as documented for the platform.

### Key Entities

- **Blocked Apps List**: The set of app identifiers the user has chosen; when the user opens one of these apps, a content notification is triggered. Must be persisted and read correctly on iOS.
- **Content Notification Schedule**: The configured interval and eligibility rules for delivering content reminders; must be honored when the app is backgrounded or terminated.
- **Notification Permission**: The system-level grant that allows the app to display notifications; must be requested and respected.

## Assumptions

- "Choose apps" refers to the blocked apps list. On iOS, when the user opens an app from this list, a content notification is sent (trigger-on-open behavior).
- "Content notification" refers to the Quran/Adhkar reminder notifications.
- The issue "notification only appears when user opens the app" indicates scheduling or background execution is not working—notifications are only triggered when the app runs (foreground), not when it is backgrounded or killed.
- TestFlight behavior should align with production; any TestFlight-specific limitation (e.g. background execution) is in scope to fix or document.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can configure choose-apps on iOS and that selection is applied correctly in 100% of valid configurations.
- **SC-002**: Content notifications are delivered when the app is backgrounded or terminated in at least 95% of cases where the interval has elapsed and system conditions allow (excluding system-level restrictions).
- **SC-003**: On TestFlight, choose-apps and content notifications exhibit no regressions compared to development builds; any known limitations are documented.
- **SC-004**: The app does not crash when notification permission is denied or when background execution is restricted by the system.
