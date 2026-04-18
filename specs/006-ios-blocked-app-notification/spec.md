# Feature Specification: iOS Blocked App Content Notifications

**Feature Branch**: `006-ios-blocked-app-notification`  
**Created**: 2026-02-16  
**Status**: Draft  
**Input**: User description: "i want to change the ios overlay integration to just send a content notification to the user when he opens a blocked app and while he using it according to the user settings"

## Clarifications

### Session 2026-02-16

- Q: Which interval should control how often content notifications are sent while the user stays in a blocked app on iOS—content notification interval (30/60/120 min) or interruption interval (5/10/15 min)? → A: Content notification interval (30/60/120 min)
- Q: When the user leaves the blocked app and later returns, what should happen to the "during usage" interval timer? → A: Reset—timer restarts when the user returns; next notification after a full interval from return
- Q: Should the ShieldConfiguration extension be removed from the iOS build, or kept but disabled? → A: Remove from build
- Q: What is the acceptable maximum delay between opening a blocked app and the content notification appearing? → A: ≤5 seconds
- Q: When notification permission is denied, how should the user be directed to enable it? → A: Existing flow only—rely on current permission request and system settings; no extra prompting

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Content Notification on Blocked App Open (Priority: P1)

When the user opens an app from their blocked list on iOS, they receive a content notification (verse or dhikr) instead of an overlay. The notification appears soon after the blocked app is opened and displays the same type of content (Quran or Adhkar) that overlays show on other platforms, according to the user's content preferences and notification settings.

**Why this priority**: This is the core change—replacing the overlay with a notification at the moment of opening a blocked app. Without this, the feature provides no intervention on iOS.

**Independent Test**: Add an app to the blocked list, enable content notifications (non-zero interval), open the blocked app. A content notification (verse or dhikr) must appear within 5 seconds. If content notifications are off, no notification is sent when opening a blocked app.

**Acceptance Scenarios**:

1. **Given** the user has added apps to the blocked list and content notifications are enabled (interval > 0), **When** the user opens one of those apps, **Then** a content notification with verse or dhikr is sent within 5 seconds.
2. **Given** content notifications are off, **When** the user opens a blocked app, **Then** no content notification is sent.
3. **Given** the user has selected Quran only in content preferences, **When** a content notification is sent for opening a blocked app, **Then** the notification displays Quran content (and not Adhkar).
4. **Given** the user has selected Adhkar only, **When** a content notification is sent, **Then** the notification displays Adhkar content.
5. **Given** the user has selected both Quran and Adhkar, **When** a content notification is sent, **Then** the notification displays either Quran or Adhkar according to the app's content rotation logic.

---

### User Story 2 - Content Notifications While Using Blocked App (Priority: P2)

While the user remains in a blocked app, content notifications continue to be sent at the interval configured in user settings (e.g., every 30 minutes, 1 hour, or 2 hours). This behavior respects the "show during usage" setting: if enabled, notifications are sent both on open and periodically while in the blocked app; if disabled, notifications are sent only when the app is first opened, not while the user stays in it.

**Why this priority**: Users who stay in blocked apps for extended periods should still receive gentle reminders. This extends the value of the feature beyond the initial open.

**Independent Test**: Add an app to the blocked list, enable content notifications (e.g., 30 minutes), enable "show during usage," open the blocked app. Stay in the app for at least one full interval. A second content notification must appear after the interval elapses.

**Acceptance Scenarios**:

1. **Given** content notifications are enabled and "show during usage" is on, **When** the user opens a blocked app and stays in it for at least one interval, **Then** a second content notification is sent after the configured interval.
2. **Given** "show during usage" is off, **When** the user opens a blocked app and stays in it, **Then** no additional content notifications are sent while the user remains in the blocked app (only the initial one on open).
3. **Given** the content notification interval is 60 minutes, **When** the user stays in a blocked app for 65 minutes, **Then** exactly one additional content notification is sent after the first interval elapses.
4. **Given** content notifications are off, **When** the user stays in a blocked app, **Then** no notifications are sent during usage regardless of "show during usage."

---

### User Story 3 - Overlay Removed on iOS (Priority: P3)

On iOS, the shield overlay that appears when opening a blocked app is no longer shown. The only intervention is the content notification. Users who open a blocked app see no overlay; they may continue using the app and receive notifications according to their settings.

**Why this priority**: Completing the switch from overlay to notifications. Ensures no conflicting or redundant overlay appears.

**Independent Test**: Add an app to the blocked list on iOS, open the blocked app. No overlay (shield screen) appears. Only a content notification is shown (if enabled). The user can use the blocked app normally without dismissing an overlay.

**Acceptance Scenarios**:

1. **Given** the user opens a blocked app on iOS, **When** the app loads, **Then** no overlay or shield screen is displayed.
2. **Given** the user has configured blocked apps, **When** they open a blocked app, **Then** the blocked app launches normally and the user can interact with it; the only intervention is the content notification (if enabled).

---

### Edge Cases

- When the user has not granted notification permission, no content notification can be delivered. The system must not crash or behave erratically; the user should be able to use the app and blocked apps normally. Rely on the existing permission request and system settings flow—no additional in-app prompts or banners are required.
- When the device restricts background activity (e.g., Low Power Mode) or the system delays notifications, the app must still attempt to schedule notifications and behave predictably when the system permits delivery.
- When the user quickly opens and closes multiple blocked apps, the system should avoid flooding notifications; at most one content notification per trigger (open or interval) should be sent, respecting the "one at a time" behavior (dismiss to allow the next).
- When the user switches between a blocked app and the Hisn app or another app and then returns to the blocked app, the "during usage" timer resets. The next notification is scheduled for a full interval from the time of return, not from when they originally entered the blocked app.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: On iOS, when the user opens an app from the blocked list, the system MUST send a content notification (verse or dhikr) within 5 seconds instead of displaying an overlay, provided content notifications are enabled (interval > 0).
- **FR-002**: On iOS, the system MUST NOT display the shield overlay when the user opens or uses a blocked app; the only intervention MUST be content notifications. The shield overlay component MUST be removed from the iOS build (not merely disabled).
- **FR-003**: Content notifications sent for blocked-app triggers MUST respect the user's content preferences (Quran only, Adhkar only, or both) and language settings.
- **FR-004**: When "show during usage" is enabled and content notifications are enabled, the system MUST send content notifications both when the user opens a blocked app and periodically while the user remains in it, at the configured content notification interval.
- **FR-005**: When "show during usage" is disabled, the system MUST send a content notification only when the user opens a blocked app, and MUST NOT send notifications while the user continues to use the blocked app.
- **FR-006**: When content notifications are off, the system MUST NOT send any content notifications for blocked-app open or usage events.
- **FR-007**: Content notifications for blocked-app triggers MUST display the same type of content (verse or dhikr) as overlays on other platforms, and MUST be tappable to open the app at that content.
- **FR-008**: The system MUST honor the "one notification at a time" rule: the user must dismiss (tap or swipe) the current content notification before the next one can be scheduled.
- **FR-009**: When the user leaves a blocked app and later returns, the "during usage" interval timer MUST reset; the next notification MUST be scheduled for a full interval from the time of return.

### Key Entities

- **Blocked Apps List**: The set of app identifiers the user has chosen to monitor. When the user opens one of these apps on iOS, a content notification is triggered instead of an overlay.
- **Content Notification Settings**: Includes the content notification interval (off, 30 min, 60 min, 120 min) and the "show during usage" toggle. These control when and how often content notifications are sent for blocked-app events.
- **Content Preferences**: The user's choice of content type (Quran only, Adhkar only, or both) and language; these determine what appears in the notification.

## Assumptions

- "Content notification" refers to the same Quran/Adhkar reminder notifications already used elsewhere in the app (e.g., when the user has not opened a blocked app for a certain time). The format and content selection logic remain unchanged; only the trigger changes (blocked-app open and usage instead of or in addition to time-based).
- "User settings" refers to: content notification interval, show during usage, content preferences (Quran/Adhkar), and language. No new settings are introduced; existing settings are reused. On iOS, the interruption interval (5/10/15 min) does not apply to blocked-app notifications; only the content notification interval (30/60/120 min) controls frequency for both initial and during-usage notifications.
- The change applies only to iOS. Android behavior (overlay when opening blocked apps) remains unchanged. The shield overlay is fully removed from the iOS build, not just disabled.
- Tapping a content notification continues to open the app at the displayed content, consistent with existing notification tap behavior.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On iOS, 100% of blocked-app open events result in a content notification (when enabled) and 0% result in an overlay.
- **SC-002**: When "show during usage" is enabled, content notifications are delivered at the configured interval while the user stays in a blocked app in at least 95% of cases where the interval has elapsed and system conditions allow.
- **SC-003**: The content notification appears within 5 seconds of opening a blocked app. Users can complete the flow (open blocked app → receive notification → tap to open app at content) with no overlay blocking the blocked app.
- **SC-004**: The app does not crash when notification permission is denied or when background execution is restricted by the system; behavior degrades gracefully (no notifications, no overlay).
- **SC-005**: Content displayed in notifications matches the user's content preferences (Quran/Adhkar/language) in 100% of notifications sent for blocked-app events.
