# Feature Specification: Fix Overlay During Blocked App Usage

**Feature Branch**: `007-fix-overlay-during-usage`  
**Created**: 2026-02-18  
**Status**: Clarified - Ready for Planning  
**Input**: User description: "the overlay for android implementation has a stting in the settings screen if the user enables it th eoverlay should also appears while using the blocked app not only when the usr open a blocked app but this feature isnt working"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Overlay Appears During Continuous Blocked App Usage (Priority: P1)

A user has enabled the "Show overlay during usage" setting in the app settings. When they open a blocked app, the overlay appears as expected. However, while they continue using the same blocked app (without closing it), the overlay should reappear at the configured interruption interval, but currently it does not. The overlay only appears when first opening the blocked app, not during continued usage.

**Why this priority**: This is the core functionality that is broken. Users who enable this setting expect to receive periodic reminders while actively using blocked apps, which is essential for the app's purpose of providing spiritual interruptions during app usage.

**Independent Test**: Can be fully tested by enabling the setting, opening a blocked app, dismissing the initial overlay, continuing to use the blocked app for longer than the interruption interval, and verifying that the overlay reappears. This delivers the expected user experience of receiving periodic reminders during extended blocked app sessions.

**Acceptance Scenarios**:

1. **Given** a user has enabled "Show overlay during usage" setting, **When** they open a blocked app and dismiss the initial overlay, **Then** the overlay should reappear after the configured interruption interval while they continue using the same blocked app
2. **Given** a user has enabled "Show overlay during usage" setting with interruption interval set to 10 minutes, **When** they use a blocked app continuously for 15 minutes after dismissing the initial overlay, **Then** the overlay should appear at least once during that period (at the 10-minute mark)
3. **Given** a user has disabled "Show overlay during usage" setting, **When** they open a blocked app and dismiss the initial overlay, **Then** the overlay should not reappear during continued usage of the same blocked app
4. **Given** a user has enabled "Show overlay during usage" setting, **When** they switch from one blocked app to another blocked app, **Then** the overlay should appear immediately for the new app (as a new app transition), and then continue to reappear during usage of that app

---

### User Story 2 - Setting Preference Persists and Syncs Correctly (Priority: P2)

The "Show overlay during usage" setting exists in the settings screen and can be toggled by users. However, the native Android service may not be reading this preference correctly, or the preference may not be syncing properly from Flutter to the native Android service.

**Why this priority**: Even if the logic is correct, if the preference isn't being read or synced properly, the feature cannot work. This must be verified and fixed to ensure the setting actually controls the behavior.

**Independent Test**: Can be fully tested by toggling the setting on/off in the settings screen, then verifying that the native service reads the correct value. This ensures the user's preference is respected.

**Acceptance Scenarios**:

1. **Given** a user enables "Show overlay during usage" in settings, **When** the setting is saved, **Then** the native Android service should read the preference as enabled
2. **Given** a user disables "Show overlay during usage" in settings, **When** the setting is saved, **Then** the native Android service should read the preference as disabled
3. **Given** a user changes the "Show overlay during usage" setting while a blocked app is open, **When** the setting is saved, **Then** the new preference value should be respected for subsequent overlay checks during that session

---

### Edge Cases

- What happens when the user switches between multiple blocked apps rapidly? The overlay should appear for each new blocked app transition, and then continue to appear during usage of whichever app they settle on
- How does the system handle the case where the interruption interval is set to 0 (show every time)? The overlay should respect the minimum 20-second interval for "during usage" scenarios while still showing immediately on app transitions
- What happens if the user dismisses the overlay and then immediately switches to a different blocked app? The overlay should appear for the new app (new transition), and the session tracking should reset
- How does the system handle app backgrounding? If the user backgrounds the blocked app and then returns to it, this should be treated as continuation of the same session. The overlay timing continues from when they left, and overlays appear at the configured interval based on when the initial overlay was shown, not immediately upon return.
- What happens if the overlay is showing and the user switches to a non-blocked app? The overlay should remain visible, and when they return to the blocked app, the session should continue appropriately

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: System MUST respect the "Show overlay during usage" setting when determining whether to show the overlay during continued blocked app usage (not just on initial app open)
- **FR-002**: System MUST show the overlay during blocked app usage at the configured interruption interval when the setting is enabled
- **FR-003**: System MUST read the "Show overlay during usage" preference value correctly from storage when checking whether to show the overlay
- **FR-004**: System MUST sync the "Show overlay during usage" preference from Flutter settings to native Android service storage when the setting is changed
- **FR-005**: System MUST track blocked app sessions correctly to distinguish between initial app open (new transition) and continued usage of the same app
- **FR-006**: System MUST apply the same interruption interval timing for "during usage" overlays as it does for initial app transition overlays
- **FR-007**: System MUST not show the overlay during usage when the setting is disabled, even if the user continues using a blocked app
- **FR-008**: System MUST reset session tracking appropriately when the user switches between different blocked apps
- **FR-009**: System MUST treat app backgrounding and return as continuation of the same session - when a user backgrounds a blocked app and returns to it, overlay timing continues from when they left (not reset as a new session)

### Key Entities *(include if feature involves data)*

- **Overlay Preference Setting**: A boolean preference stored in app settings that controls whether overlays appear during continued blocked app usage (not just on app open). Must sync between Flutter UI and native Android service.
- **Blocked App Session**: A tracking mechanism that identifies when a user is actively using a blocked app, distinguishing between initial app open and continued usage of the same app.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: When "Show overlay during usage" is enabled, users receive overlay interruptions during continued blocked app usage at the configured interval (e.g., if interval is 10 minutes, overlay appears at least once every 10 minutes during continuous usage)
- **SC-002**: The overlay preference setting correctly controls behavior - when enabled, overlays appear during usage; when disabled, they do not appear during usage (only on app open)
- **SC-003**: Setting changes take effect immediately - users who toggle the setting see the new behavior reflected without needing to restart the app or wait for extended periods
- **SC-004**: The feature works reliably across different interruption interval settings (0 minutes, 5 minutes, 10 minutes, 30 minutes, etc.) - overlays appear at the correct intervals during usage
- **SC-005**: Session tracking works correctly - users switching between blocked apps see overlays for each new app, and continued usage of a single app triggers overlays at the configured interval

## Assumptions

- The interruption interval setting is already working correctly for initial app transitions
- The overlay dismissal mechanism is functioning properly
- The preference storage system (Flutter SharedPreferences syncing to native) exists but may have a bug in syncing or reading the "Show overlay during usage" preference
- The polling mechanism that checks for blocked apps is functioning correctly
- The minimum 20-second interval enforcement should apply to "during usage" overlays, not just initial transitions
- When a user switches to a different blocked app, this should be treated as a new app transition (overlay appears immediately), and then the "during usage" logic applies to the new app
- App backgrounding and return should be treated as continuation of the same session - overlay timing continues from when the user left, not reset as a new session

## Dependencies

- Existing overlay display system
- Existing preference storage and sync mechanism between Flutter and native Android
- Existing blocked app detection and monitoring service
- Existing interruption interval configuration system
