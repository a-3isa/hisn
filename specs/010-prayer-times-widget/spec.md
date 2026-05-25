# Feature Specification: Prayer Times Home Screen Widget

**Feature Branch**: `010-prayer-times-widget`  
**Created**: 2026-02-26  
**Status**: Draft  
**Input**: User description: "I want to add a widget for the prayer times so that the user can put it on his home screen"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Add Prayer Times Widget to Home Screen (Priority: P1)

A user who already has prayer times enabled in the app wants to see today's five prayer times at a glance on their home screen without opening the app. They long-press their home screen, select "Widgets", find the Hisn prayer times widget, and place it. The widget displays Fajr, Dhuhr, Asr, Maghrib, and Isha times for today, with the next upcoming prayer visually highlighted.

**Why this priority**: This is the core value of the feature — quick access to prayer times without app launch. Without this, the feature has no purpose.

**Independent Test**: Can be fully tested by adding the widget to the home screen and verifying all five prayer times are displayed correctly and match the times shown inside the app.

**Acceptance Scenarios**:

1. **Given** prayer times are enabled in app settings and the user has set their location, **When** the user adds the Hisn prayer times widget to their home screen, **Then** the widget displays today's five prayer times (Fajr, Dhuhr, Asr, Maghrib, Isha) with correct times matching in-app values.
2. **Given** the widget is on the home screen, **When** the user views it at any point during the day, **Then** the next upcoming prayer is visually highlighted/distinguished from the others.
3. **Given** the widget is on the home screen, **When** midnight passes (new day), **Then** the widget updates to show the new day's prayer times.

---

### User Story 2 - Widget Reflects Settings Changes (Priority: P2)

A user changes their location or calculation method in the app's settings. The prayer times widget on their home screen updates to reflect the new settings without the user needing to remove and re-add the widget.

**Why this priority**: Without this, the widget could show stale or incorrect times after a settings change, eroding user trust.

**Independent Test**: Can be tested by changing the calculation method in settings, then returning to the home screen and verifying the widget shows updated times.

**Acceptance Scenarios**:

1. **Given** the widget is displayed on the home screen, **When** the user changes their location in the app settings, **Then** the widget updates to show prayer times for the new location.
2. **Given** the widget is displayed on the home screen, **When** the user changes the calculation method (e.g., from Egyptian to Muslim World League), **Then** the widget updates to reflect times calculated with the new method.

---

### User Story 3 - Bilingual Widget Display (Priority: P2)

A user who uses the app in Arabic sees the widget with Arabic prayer names and right-to-left layout. A user who uses the app in English sees English prayer names with left-to-right layout.

**Why this priority**: The app supports both Arabic and English. The widget should match the user's language preference for consistency.

**Independent Test**: Can be tested by switching the app language in settings and verifying the widget displays prayer names in the correct language with appropriate layout direction.

**Acceptance Scenarios**:

1. **Given** the app is set to Arabic, **When** the user views the widget, **Then** prayer names are displayed in Arabic (الفجر، الظهر، العصر، المغرب، العشاء) with right-to-left layout.
2. **Given** the app is set to English, **When** the user views the widget, **Then** prayer names are displayed in English (Fajr, Dhuhr, Asr, Maghrib, Isha) with left-to-right layout.

---

### User Story 4 - Widget Tap Opens App (Priority: P3)

A user taps on the prayer times widget and is taken to the app's home screen where the full prayer times section is visible.

**Why this priority**: Provides a natural bridge from the widget to the full app experience but is not essential for the widget's primary function.

**Independent Test**: Can be tested by tapping the widget and verifying the app opens to the home screen.

**Acceptance Scenarios**:

1. **Given** the widget is displayed on the home screen, **When** the user taps anywhere on the widget, **Then** the Hisn app opens to the home screen.

---

### Edge Cases

- What happens when prayer times are not enabled in the app? The widget displays a message prompting the user to enable prayer times and set their location in the app.
- What happens when the user has never opened the app after installing but adds the widget? The widget shows a setup prompt directing the user to open the app and configure prayer settings.
- What happens if the device is offline? Prayer times are calculated locally (the adhan library does not require network), so the widget works offline as long as settings have been configured previously.
- What happens after the last prayer (Isha) has passed? The next-prayer highlight wraps to the next day's Fajr if available, or no prayer is highlighted until the new day's times are calculated.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST provide home screen widgets in two size variants (small and medium) that display today's five daily prayer times (Fajr, Dhuhr, Asr, Maghrib, Isha).
- **FR-002**: The widget MUST visually highlight/distinguish the next upcoming prayer from the others.
- **FR-013**: The medium widget MUST display the current Hijri date.
- **FR-014**: The medium widget MUST display a countdown to the next upcoming prayer in "Xh Ym" format (e.g., "1h 23m"), updating every minute.
- **FR-015**: The widget MUST adapt its color scheme to the device's current light/dark mode setting, ensuring readability in both modes.
- **FR-003**: The widget MUST update its displayed times at least once daily (at midnight or when new prayer times become available).
- **FR-004**: The widget MUST update the next-prayer highlight as each prayer time passes throughout the day.
- **FR-005**: The widget MUST reflect changes to prayer settings (location, calculation method, madhab) without requiring the user to remove and re-add the widget.
- **FR-006**: The widget MUST display prayer names in the user's configured app language (Arabic or English).
- **FR-007**: The widget MUST respect the layout direction matching the app language (RTL for Arabic, LTR for English).
- **FR-008**: When tapped, the widget MUST open the Hisn app.
- **FR-009**: When prayer times are not configured (disabled or no location set), the widget MUST display a prompt directing the user to configure prayer settings in the app.
- **FR-010**: The widget MUST be available on both Android and iOS platforms.
- **FR-011**: The widget MUST work offline using locally calculated prayer times.
- **FR-012**: The widget MUST use the same prayer time calculation as the in-app prayer times display, ensuring consistency.

### Key Entities

- **Prayer Time Entry**: A single prayer's name and time (e.g., Fajr at 5:23 AM). Five entries compose a full day's prayer times.
- **Widget State**: The current display state of the widget — either "configured" (showing times) or "unconfigured" (showing setup prompt).
- **Next Prayer Indicator**: A visual marker on the prayer entry that is next upcoming, advancing automatically as the day progresses. In the medium widget, accompanied by a countdown (hours/minutes remaining).
- **Hijri Date**: The current Islamic calendar date, displayed in the medium widget.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can view all five daily prayer times on the home screen widget without opening the app.
- **SC-002**: Prayer times shown in the widget match the in-app prayer times with 100% accuracy.
- **SC-003**: The next-prayer highlight and countdown update correctly as each prayer time passes, with no more than 1 minute of delay.
- **SC-004**: The widget reflects settings changes (location, method) within 5 minutes of the change being saved.
- **SC-005**: The widget is available in both Arabic and English, matching the user's app language preference.
- **SC-006**: The widget functions correctly offline after initial setup.
- **SC-007**: The widget is discoverable in both the Android widget picker and the iOS widget gallery.

## Clarifications

### Session 2026-02-26

- Q: Widget size — small (2x2), medium (4x2), or both? → A: Both sizes. Offer a small (2x2) and a medium (4x2) variant so the user can choose.
- Q: Additional info beyond prayer times? → A: Times + Hijri date + countdown to next prayer (no city name). Displayed in the medium widget; small widget shows times only.
- Q: Widget theme — always dark or system-adaptive? → A: System-adaptive. Widget follows the device's light/dark mode setting.
- Q: Countdown update frequency? → A: Minute-level precision. Updates every minute, displayed as "Xh Ym" format.

## Assumptions

- Prayer time calculation uses the existing `adhan` library and `PrayerTimeSettings` model already in the app. No new calculation logic is needed.
- Prayer times are already synced to native storage (SharedPreferences on Android, UserDefaults on iOS) by the existing `PrayerService`. The widget reads from this existing data source.
- The widget is offered in two size variants: small (2x2) and medium (4x2). The small variant shows compact prayer times; the medium variant shows full prayer names, times, and additional context.
- The widget's visual design should be consistent with the app's styling but adapts to the device's light/dark mode (system-adaptive theme).

## Dependencies

- Prayer times must be enabled and a location set in the app for the widget to display times. This is an existing prerequisite for the in-app prayer feature.
- Native platform widget frameworks are required: Android AppWidget API and iOS WidgetKit.
