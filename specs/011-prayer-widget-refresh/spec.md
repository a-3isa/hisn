# Feature Specification: Prayer Widget Refresh Button

**Feature Branch**: `011-prayer-widget-refresh`  
**Created**: 2026-03-04  
**Status**: Draft  
**Input**: User description: "i want to add a refresh button on the prayer widget at home screen so that if the user changes his position the prayers time can be updated or does this is done automatically"

## Clarifications

### Session 2026-03-04

- Q: When the user taps refresh, which location should be used to recalculate prayer times? → A: Get the device's current location first; if available, use it for recalculation and then update stored location.
- Q: When refresh cannot complete (e.g. no location, permission denied, or calculation error), how should the user be informed? → A: Toast/snackbar.
- Q: Where should the refresh control appear on the prayer widget? → A: Icon in widget header/title area.
- Q: Should the refresh control and any related messages (e.g. error toast text) be localized (e.g. Arabic and English)? → A: Yes, fully localized.
- Q: Should the refresh icon have an accessible label (e.g. for screen readers)? → A: No; icon-only is sufficient.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Manual Refresh After Location Change (Priority: P1)

A user has changed their location (e.g. by traveling) or wants to sync prayer times to their current position. They tap a refresh control on the prayer widget; the app gets the device's current location (if available), uses it to recalculate prayer times, updates the stored location when current location is used, and displays the new times. If current location is unavailable, the widget uses the last stored location for recalculation.

**Why this priority**: This is the core value—giving users explicit control to update prayer times when they know their position has changed.

**Independent Test**: User opens home screen, taps the refresh control on the prayer widget; the app fetches current device location (when available), recalculates and displays updated prayer times, and updates stored location when current location was used.

**Acceptance Scenarios**:

1. **Given** the user is on the home screen with the prayer widget visible, **When** the user taps the refresh control on the prayer widget, **Then** the widget shows a loading or updating state and then displays recalculated prayer times.
2. **Given** the user taps the refresh control, **When** device location is available, **Then** the system uses current location for recalculation, updates stored location, and the widget shows prayer times for that location.
3. **Given** the user taps the refresh control, **When** prayer times are still loading, **Then** the control indicates that an update is in progress (e.g. disabled or showing a brief loading state) so the user does not tap repeatedly.

---

### User Story 2 - Clear Feedback and Error Handling (Priority: P2)

When the user taps refresh, they receive clear feedback that the action was recognized and whether the update succeeded or failed (e.g. no location available, permission denied).

**Why this priority**: Users need to understand that their tap did something and whether times are valid or need attention.

**Independent Test**: User taps refresh; they see a short loading/feedback state, then either updated times or a clear indication that refresh could not complete (e.g. message or unchanged state with explanation).

**Acceptance Scenarios**:

1. **Given** the user taps the refresh control, **When** prayer times are recalculated successfully, **Then** the widget shows the new times and the refresh control returns to normal state.
2. **Given** the user taps the refresh control, **When** location is unavailable or prayer times cannot be calculated, **Then** the user sees a toast or snackbar with an appropriate message and the refresh control returns to normal so they can try again or fix settings.

---

### Edge Cases

- What happens when the user taps refresh repeatedly in quick succession? The system should debounce or ignore duplicate requests until the current refresh completes.
- What happens when location permission is denied or current location is unavailable? The system MUST use the last stored location for recalculation; if no stored location exists, show a clear state (e.g. “Update location in settings” or similar) without crashing.
- What happens when the user has disabled prayer times in settings? The widget should not show the refresh control, or the refresh action should be consistent with the widget’s disabled/unconfigured state.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The prayer widget on the home screen MUST expose a visible refresh control (icon) in the widget header or title area that the user can tap to trigger a refresh of prayer times.
- **FR-002**: When the user activates the refresh control, the system MUST attempt to get the device's current location; if available, use it to recalculate prayer times and update the stored location; otherwise use the last stored location. The widget MUST then display the recalculated prayer times.
- **FR-003**: During refresh, the widget MUST provide feedback (e.g. loading or disabled state) so the user knows the action is in progress; after completion, the control MUST return to a normal state.
- **FR-004**: If refresh cannot complete (e.g. no location, calculation error), the system MUST leave the widget in a consistent state and MUST inform the user via a toast or snackbar (brief, auto-dismissing message at top or bottom of screen) without blocking the UI.
- **FR-005**: Rapid repeated taps on the refresh control MUST NOT trigger multiple concurrent refreshes; the system MUST debounce or ignore further taps until the current refresh completes.
- **FR-006**: The presence and behavior of the refresh control MUST be consistent with the prayer widget’s configuration (e.g. hidden or non-functional when prayer times are disabled or unconfigured).
- **FR-007**: All related user-facing messages (e.g. toast/snackbar on failure) MUST be localized and use the app's current locale (e.g. Arabic and English). The refresh control does not need an accessible label; icon-only is sufficient.

### Key Entities

- **Prayer widget**: The in-app widget on the home screen that displays prayer times; it is the place where the refresh control is added.
- **Prayer times**: Calculated times (e.g. Fajr, Dhuhr, Asr, Maghrib, Isha) derived from location and calculation method; they are the data refreshed when the user taps the control.
- **Refresh control**: The user-facing icon in the widget header or title area that triggers recalculation and update of the displayed prayer times.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can update prayer times from the home screen in one tap (refresh control), and the updated times appear within 5 seconds under normal conditions.
- **SC-002**: After a location change (or update in settings), users can get updated prayer times on the home screen without navigating away and back, in at least 95% of successful refresh attempts.
- **SC-003**: Duplicate taps on the refresh control do not cause multiple simultaneous refresh operations; at most one refresh runs at a time.
- **SC-004**: When refresh fails (e.g. no location), the user receives a clear indication and can retry or adjust settings; the app remains stable (no crashes or stuck loading).

## Assumptions

- On refresh, the system tries device current location first; when available, it is used for recalculation and the stored location is updated. When current location is unavailable, the last stored location is used. Any existing automatic refresh behavior (e.g. on app resume) remains unchanged.
- “Position” in the user request means the user’s location used for prayer calculation (e.g. after changing location in settings or after the device location has been updated). The refresh control lets the user sync to current device location (and update stored location) or recalculate from stored location when current location is unavailable; automatic background location-based refresh is out of scope for this feature.
