# Feature Specification: In-App Store Review Prompt

**Feature Branch**: `008-app-review-popup`  
**Created**: 2025-02-21  
**Status**: Draft  
**Input**: User description: "add pop up widget in the forth opening of the app to ask the user to make a review of the app on the store and if he cencels it make it pop every 4 openings"

## Clarifications

### Session 2025-02-21

- Q: When should the review popup appear on an eligible open (e.g. the 4th)? → A: After the main screen (e.g. home) is visible, with an optional short delay (e.g. 1–2 seconds) so the user sees the app first.
- Q: Should the review prompt (title, message, and buttons) be localized? → A: Yes — use the same languages the app supports (e.g. Arabic and English).
- Q: When the app is launched in overlay-only mode, should that count as an "app open" for the review counter? → A: No — only count when the main app (non-overlay) is opened; overlay-only launches do not increment the count.
- Q: If the user taps "Review" but the store fails to open (e.g. no network), treat as accepted or dismissed? → A: Treat as dismissed — show the prompt again after four more main-app opens.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - First-Time Review Prompt (Priority: P1)

When a user has opened the app four times, they see a popup inviting them to leave a review on the store, shown after the main screen (e.g. home) is visible, with an optional short delay (e.g. 1–2 seconds). The popup is non-intrusive and can be dismissed. This gives engaged users a natural moment to rate the app without being asked too early.

**Why this priority**: Core requirement; the feature has no value without the initial prompt on the fourth open.

**Independent Test**: Open the app four times (counting each time the app is brought to foreground / started from cold or background). On the fourth open, the review prompt appears. Can be tested by resetting stored open count and repeating.

**Acceptance Scenarios**:

1. **Given** the user has never been shown the review prompt, **When** they open the app for the fourth time (fourth session), **Then** a popup is displayed asking them to review the app on the store.
2. **Given** the user has opened the app fewer than four times, **When** they open the app, **Then** no review popup is shown.
3. **Given** the prompt is shown on the fourth open, **When** the user views it, **Then** they can either accept (go to store) or cancel/dismiss the popup.

---

### User Story 2 - Re-Prompt After Dismissal Every Four Openings (Priority: P1)

If the user dismisses or cancels the review popup, they are not nagged on every open. Instead, the prompt appears again only after every four additional app openings (e.g. 8th, 12th, 16th open).

**Why this priority**: Directly specified behavior; balances reminder with not being annoying.

**Independent Test**: Trigger the prompt on the 4th open, dismiss it. Open the app four more times (5th, 6th, 7th, 8th). On the 8th open the prompt appears again. Repeat for 12th, 16th, etc.

**Acceptance Scenarios**:

1. **Given** the user dismissed the review prompt on the 4th open, **When** they open the app the 5th, 6th, and 7th times, **Then** no review popup is shown.
2. **Given** the user dismissed the review prompt on the 4th open, **When** they open the app for the 8th time, **Then** the review popup is shown again.
3. **Given** the user dismissed the prompt again on the 8th open, **When** they open the app for the 9th, 10th, and 11th times, **Then** no popup is shown; **When** they open for the 12th time, **Then** the popup is shown again.
4. **Given** the user has accepted (e.g. gone to the store or completed review), **When** they open the app again, **Then** the review popup is not shown again (no repeated prompts after successful action).

---

### Edge Cases

- What happens when the user opens the app from a killed state versus from background? Each main-app open (cold start or resume to main app) counts as one "opening"; open count is incremented once per such session. Overlay-only launches do not increment the count.
- How does the system handle the very first install? Open count starts at zero; first three opens do not show the prompt; fourth does.
- If the store or review flow is unavailable (e.g. no network, unsupported region), the user can still dismiss the popup; the next prompt follows the same "every 4 openings after dismissal" rule. If the user taps "Review" but the store fails to open, treat as dismissed (show again after four more main-app opens).
- If the user has already reviewed (e.g. via store directly), the app may still show the prompt unless "user completed review" is detectable or we choose to stop after they tap "Review" (assumption: once they accept and go to store, we do not show again).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST count how many times the app has been opened (session count) and persist this count across app restarts.
- **FR-002**: The system MUST show a single review-request popup when the open count reaches 4 (fourth opening), and only then for the first time.
- **FR-003**: The popup MUST offer the user a clear way to go to the store to leave a review and a clear way to cancel or dismiss without leaving.
- **FR-004**: If the user cancels or dismisses the popup, the system MUST not show the review popup again until four more app openings have occurred (e.g. next at 8, then 12, then 16).
- **FR-005**: The system MUST persist the fact that the user dismissed the prompt (and at which open count) so that the "every 4 openings after dismissal" rule works across restarts.
- **FR-006**: Once the user accepts and is taken to the store (or completes the review flow), the system MUST stop showing the review popup on subsequent openings.
- **FR-007**: The review prompt MUST be shown in the main app experience (not during overlay-only or minimal UI launches) so the user sees it in normal usage.
- **FR-008**: The review popup MUST be shown after the main screen (e.g. home) is visible, with an optional short delay (e.g. 1–2 seconds) so the user sees the app first, not immediately on app become-visible.
- **FR-009**: The review prompt (title, message, and buttons) MUST be localized in the same languages the app supports (e.g. Arabic and English).
- **FR-010**: Only main-app opens (non-overlay launches) MUST be counted; overlay-only launches MUST NOT increment the app open count.
- **FR-011**: If the user taps "Review" but the store fails to open (e.g. no network), the system MUST treat the action as dismissed and show the prompt again after four more main-app opens (not as accepted).

### Key Entities

- **App open count**: Number of times the main app (non-overlay) has been opened (incremented once per main-app session; overlay-only launches do not count). Persisted.
- **Review prompt state**: Whether the user has never been prompted, has been prompted and dismissed (with count at last dismissal), or has accepted (opened store / completed review). Persisted so behavior is correct after restart.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users who have opened the app at least four times see the review prompt exactly once on the 4th open (or on the next eligible open after a dismissal).
- **SC-002**: After a user dismisses the prompt, the prompt does not reappear until four more app openings have occurred (verifiable by counting opens and checking prompt visibility).
- **SC-003**: Users who accept and go to the store are not shown the review prompt again on later opens.
- **SC-004**: The prompt is only shown in the main app context (not in overlay or secondary entry points), so it does not interrupt overlay-only flows.
