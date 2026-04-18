# Feature Specification: Overlay and Notification Tap-to-Content Navigation

**Feature Branch**: `002-overlay-tap-navigation`  
**Created**: 2025-02-14  
**Status**: Draft  
**Input**: User description: "thenavigation from the overlay isnt working; i want the user when he taps on the content of the overlay or notification to snd the user to continue the content whether it is quraan or adhkar"

## Clarifications

### Session 2025-02-14

- Q: Which destination should the app use when the tapped content is unavailable? → A: Home screen only
- Q: Which parts of the overlay should be tappable for navigation? → A: Content/text body only (Arabic, reference, transliteration area); padding, decorative areas, and buttons may have their own behavior
- Q: What screen should the user see when tapping Adhkar content? → A: Adhkar detail screen (dedicated screen for the specific Adhkar item)
- Q: Should we define a numeric time limit for navigation completion? → A: Keep "perceived as immediate" / "a few seconds"; numeric targets deferred to planning

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Tap on Overlay Opens App at Same Content (Priority: P1)

When the intervention overlay is showing a content snippet (Quran or Adhkar), the user can tap on the overlay content. The app must open (or come to foreground) and display that same content so the user can continue—Quran at the shown chunk or Adhkar at the shown item.

**Why this priority**: Overlay is a primary engagement surface; broken tap navigation blocks users from continuing where they left off.

**Independent Test**: Trigger overlay with Quran or Adhkar content, tap on the content/text body (Arabic, reference, transliteration area—not padding, decorative areas, or buttons). App opens and shows the Quran reader at that chunk or the Adhkar detail screen for that item. No extra steps required.

**Acceptance Scenarios**:

1. **Given** the overlay is displaying a Quran chunk (e.g. Surah X, verses A–B), **When** the user taps on the content/text body (Arabic, reference, transliteration area), **Then** the app opens and the Quran reader is shown at the position of that chunk so the user can continue reading.
2. **Given** the overlay is displaying an Adhkar item, **When** the user taps on the content/text body, **Then** the app opens and the Adhkar detail screen for that item is shown so the user can continue.
3. **Given** the app was in background or not running, **When** the user taps the overlay content, **Then** the app is brought to foreground or launched and navigates to the correct content (Quran or Adhkar) as above.

---

### User Story 2 - Tap on Notification Opens App at Same Content (Priority: P2)

When a content notification (Quran or Adhkar) is shown, the user can tap the notification. The app must open and display that same content so the user can continue—Quran at the shown chunk or Adhkar at the shown item.

**Why this priority**: Notifications are a key entry point; tap must lead to the advertised content without confusion.

**Independent Test**: Trigger a content notification (Quran or Adhkar), tap the notification. App opens and shows the Quran reader at that chunk or the Adhkar detail for that item.

**Acceptance Scenarios**:

1. **Given** a notification is showing a Quran chunk, **When** the user taps the notification, **Then** the app opens and the Quran reader is shown at the position of that chunk so the user can continue reading.
2. **Given** a notification is showing an Adhkar item, **When** the user taps the notification, **Then** the app opens and the Adhkar detail screen for that item is shown so the user can continue.
3. **Given** the app was not running, **When** the user taps the notification, **Then** the app launches and navigates to the correct content (Quran or Adhkar) as above.

---

### Edge Cases

- When the user taps overlay or notification while the app is already open on another screen, the app must still navigate to the tapped content (Quran chunk or Adhkar item) and show it.
- When the tapped content is no longer valid (e.g. data changed or unavailable), the system must open the app and navigate to the home screen with no crash.
- When the user taps multiple times quickly, the system must handle it without duplicate navigation or inconsistent state (e.g. single navigation to the intended content).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: When the user taps on the content/text body of the intervention overlay (Arabic, reference, transliteration area—not padding, decorative areas, or buttons), the system MUST open or bring the app to foreground and navigate to that content so the user can continue (Quran reader at chunk, or Adhkar detail for that item).
- **FR-002**: When the user taps a content notification (Quran or Adhkar), the system MUST open or bring the app to foreground and navigate to that content so the user can continue (Quran reader at chunk, or Adhkar detail for that item).
- **FR-003**: Navigation from overlay or notification MUST support both Quran and Adhkar content types and show the correct destination for each.
- **FR-004**: Tapping overlay or notification MUST work whether the app is in foreground, background, or not running; navigation MUST occur after the app is ready.
- **FR-005**: If the specific content referenced by the tap is unavailable, the system MUST open the app without crashing and navigate to the home screen.

### Key Entities

- **Overlay content**: The snippet (Quran chunk or Adhkar item) currently displayed on the intervention overlay; identified so the app can open at the same place.
- **Notification content**: The snippet (Quran chunk or Adhkar item) attached to the notification; identified so the app can open at the same place.
- **Destination**: Either Quran reader at a given chunk position or Adhkar detail screen for the specific Adhkar item.

## Assumptions

- "Continue the content" means: for Quran, open the reader at the chunk that was shown; for Adhkar, open the Adhkar detail screen for that specific item (supplication text, source, etc.).
- A dedicated "Go to Source" (or similar) control may still exist; this feature ensures that tapping the **content/text body** of the overlay (Arabic, reference, transliteration area) or the notification itself also performs navigation. Only the content area is required to be tappable; padding, decorative areas, and buttons may have separate behavior.
- Platform behavior (e.g. Android overlay vs iOS notification) may differ in how the tap is delivered; the outcome (open app and show correct content) is the same.
- Navigation timing: "a few seconds" / "perceived as immediate" is sufficient for the spec; numeric performance targets are deferred to planning.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can open the app and reach the exact content (Quran chunk or Adhkar item) they were shown by tapping the overlay content in 100% of valid overlay displays.
- **SC-002**: Users can open the app and reach the exact content they were shown by tapping the content notification in 100% of valid notifications.
- **SC-003**: Navigation from overlay or notification completes within a few seconds of tap (user perceives immediate transition to the correct screen).
- **SC-004**: No crash or indefinite loading when tapping overlay or notification from any app state (foreground, background, not running); invalid or missing content results in navigation to the home screen.
