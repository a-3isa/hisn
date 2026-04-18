# Feature Specification: Select All and Content Type Integration

**Feature Branch**: `009-select-all-content-type`  
**Created**: 2026-02-26  
**Status**: Draft  
**Input**: User description: "add a select all option in the app selection screen and fully integrate it, also i want to fully integrate the content type option in the settings screen because the default is only quraan but the app shows me both the content"

## Clarifications

### Session 2026-02-26

- Q: Scope of "Select all" / "Deselect all" when search or filter is active? → A: Apply only to the currently visible (filtered) apps when a search or filter is active (Option A).
- Q: Fallback when the chosen content type has no content available? → A: Show the other content type when the selected type has no content available (fallback to other type).
- Q: Select all / Deselect all when the app list is empty or still loading? → A: Visible but disabled when empty or loading; enable when the list has loaded (Option B).
- Q: Single control vs two controls for Select all / Deselect all? → A: One control that toggles (e.g. "Select all" when not all visible selected, "Deselect all" when all visible selected) (Option A).
- Q: Localization of new strings (Select all, Deselect all)? → A: Yes; all new strings MUST be localized via the app's l10n (no hardcoded English-only labels).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Select All on App Selection (Priority: P1)

As a user on the app selection screen, I want a "Select all" control so I can quickly select or clear all listed apps in one action, and have that choice persisted and reflected everywhere the app list is used (e.g. protection, sync with native).

**Why this priority**: Reduces friction when configuring which apps to protect; default is Quran-only content, so app selection is a primary configuration surface.

**Independent Test**: Open app selection, use "Select all" (or "Deselect all"), leave the screen, return and confirm selection state is unchanged; trigger an overlay or native flow that uses the app list and confirm the same set is used.

**Acceptance Scenarios**:

1. **Given** the app selection screen is open with some apps listed, **When** the user taps "Select all", **Then** every listed app is selected and the selection is persisted and synced to native where applicable.
2. **Given** all listed apps are selected, **When** the user taps "Deselect all" (or equivalent), **Then** every listed app is deselected and the change is persisted and synced.
3. **Given** the user has used Select all or Deselect all, **When** the user leaves and re-enters the app selection screen, **Then** the same selection state is shown.
4. **Given** the user has selected apps via Select all, **When** overlays or native monitoring use the app list, **Then** the same selected set is used (full integration).

---

### User Story 2 - Content Type Setting Fully Respected (Priority: P1)

As a user who has set "Quran only" (or "Adhkar only") in Settings, I expect to see only that content type in overlays, notifications, and any in-app content that is driven by the content type setting. Today the default is Quran only but the app still shows both; the setting must be the single source of truth everywhere.

**Why this priority**: Directly addresses user-reported bug (setting ignored); affects core value of the app (what content is shown).

**Independent Test**: Set content type to "Quran only" in Settings, trigger overlays/notifications and open in-app content surfaces; confirm only Quran appears. Repeat for "Adhkar only" and "Both".

**Acceptance Scenarios**:

1. **Given** content type is "Quran only", **When** the next overlay or content notification is shown, **Then** only Quran content is displayed (no Adhkar).
2. **Given** content type is "Adhkar only", **When** the next overlay or content notification is shown, **Then** only Adhkar content is displayed (no Quran).
3. **Given** content type is "Both (Quran & Adhkar)", **When** content is shown, **Then** either type may appear according to existing scheduling behavior.
4. **Given** the user changes content type in Settings, **When** they next see scheduled content (overlay, notification, or in-app), **Then** the new preference is applied without requiring an app restart.
5. **Given** content type is "Quran only" or "Adhkar only", **When** any code path chooses or displays scheduled/instant content (including fallback and home/overlay/notification), **Then** only the enabled type(s) are considered or shown.

---

### Edge Cases

- When the app list is empty or still loading: Select all / Deselect all MUST be visible but disabled; they are enabled only when the list has loaded. Do not persist an empty "all selected" as if it were meaningful.
- What happens when content type is "Quran only" but no Quran content is available (e.g. data not loaded)? System MAY show the other content type (Adhkar) as fallback so the user still sees content.
- What happens when the user has "Adhkar only" and no Adhkar content is available? System MAY show the other content type (Quran) as fallback so the user still sees content.
- Search/filter on app selection: "Select all" and "Deselect all" apply only to the currently visible (filtered) list when a filter is active; when no filter is active, they apply to the full list.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The app selection screen MUST offer a single control that toggles between "Select all" and "Deselect all": it shows "Select all" when not all apps in scope are selected, and "Deselect all" when all apps in scope are selected; the action applies to every app in the current scope (full list, or currently visible filtered list when a filter is active).
- **FR-001b**: When the app list is empty or still loading, Select all and Deselect all MUST be visible but disabled; they MUST be enabled only when the list has loaded.
- **FR-001c**: All new user-facing strings for this feature (e.g. Select all, Deselect all) MUST be localized via the app's localization (l10n) system; no hardcoded English-only labels.
- **FR-002**: Selection state (which apps are selected) MUST be persisted and MUST be the same set used by overlay, notification, and native monitoring flows (full integration).
- **FR-003**: The content type setting in Settings (Quran only, Adhkar only, Both) MUST be the single source of truth for what content type is allowed when choosing or displaying content in overlays, content notifications, and any in-app surfaces that show scheduled or instant content.
- **FR-004**: When content type is "Quran only", the system MUST NOT display or schedule Adhkar content when Quran content is available; when "Adhkar only", the system MUST NOT display or schedule Quran content when Adhkar content is available. When no content of the selected type is available, the system MAY show the other content type as fallback so the user still sees content.
- **FR-005**: When content type is "Both", the system MAY show either Quran or Adhkar according to existing scheduling logic.
- **FR-006**: A change to the content type setting MUST take effect for the next scheduled content and for any subsequent content selection without requiring the user to restart the app.
- **FR-007**: All code paths that select or display scheduled/instant content (including fallback and mixed-content pools) MUST respect the content type setting (filter by enabled types only).

### Key Entities

- **App selection set**: The set of app package identifiers the user has chosen to protect. Must be persisted, synced to native where applicable, and used consistently by overlay and monitoring logic.
- **Content type preference**: User choice among Quran only, Adhkar only, or Both. Stored in settings; must be read whenever content is selected or displayed and only enabled types may be shown.

## Assumptions

- "Select all" and "Deselect all" apply to the list as presented: when a search/filter is active, only currently visible (filtered) apps are in scope; when no filter is active, the full list is in scope.
- Content type options remain: Quran only, Adhkar only, Both. No new content types are introduced by this feature.
- Native (Android/iOS) components that display or choose content can receive the content type preference (or a filtered content payload) so they do not show disabled types.
- Default content type remains "Quran only"; no change to default is required.
- When no content of the selected type (Quran only or Adhkar only) is available, the system may show the other content type as fallback so the user still sees content.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can select or deselect all apps on the app selection screen in one action, and the selection is retained after leaving and re-entering the screen.
- **SC-002**: The same set of selected apps is used by overlay, notification, and native monitoring flows (no divergence between app selection screen and runtime behavior).
- **SC-003**: When the user sets content type to "Quran only", all scheduled/displayed content in overlays and content notifications is Quran whenever Quran content is available; when set to "Adhkar only", all is Adhkar whenever Adhkar is available. When no content of the selected type is available, the other type may be shown as fallback.
- **SC-004**: Changing the content type in Settings affects the next and all subsequent content without an app restart; verifiable by changing the setting and triggering overlays/notifications.
- **SC-005**: Users can rely on the content type setting to control what content they see; no incorrect type is shown after a preference change.
