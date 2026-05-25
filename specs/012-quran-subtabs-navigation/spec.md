# Feature Specification: Quran Screen Sub-Tabs Navigation

**Feature Branch**: `012-quran-subtabs-navigation`
**Created**: 2026-03-14
**Status**: Draft
**Input**: User description: "i want to add sub tabs to quran_screen.dart, one for the surah name other for the page number and one for the juz and hizb and its parts"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Browse Quran by Surah (Priority: P1)

A user opens the Quran screen and sees a tab bar with three tabs. The first tab "Surah" (السور) is selected by default and displays the existing list of all 114 surahs, exactly as the current screen works. The user taps any surah card to open it.

**Why this priority**: This is the primary existing use case and must remain fully functional. The tab wrapping is the minimum required change to deliver the feature shell.

**Independent Test**: Open the Quran screen, verify the Surah tab is active by default, verify all 114 surahs appear, tap one to navigate — everything works as before.

**Acceptance Scenarios**:

1. **Given** the Quran screen is open, **When** it loads, **Then** the Surah tab is selected by default and the list of 114 surahs is displayed.
2. **Given** the Surah tab is active, **When** the user taps a surah card, **Then** the surah opens just as it does today.
3. **Given** the user is on another tab, **When** they tap the Surah tab, **Then** the surah list is shown with the previously scrolled position preserved.

---

### User Story 2 - Browse Quran by Page Number (Priority: P2)

A user taps the "Page" (الصفحات) tab. A scrollable list of all 604 Madani Mushaf pages appears. Each entry shows the page number and the surah name(s) present on that page. Tapping a page entry navigates directly to that page in the Quran reader.

**Why this priority**: Allows users familiar with the physical Mushaf to jump directly to a known page number — a widely used navigation method for memorizers and students.

**Independent Test**: Switch to the Page tab, verify 604 entries are shown, tap a page entry, and confirm the reader opens at the correct page.

**Acceptance Scenarios**:

1. **Given** the Quran screen is open, **When** the user taps the Page tab, **Then** a list of all 604 pages is displayed.
2. **Given** the Page tab is active, **When** an entry is rendered, **Then** it shows the page number and the primary surah name(s) on that page.
3. **Given** the Page tab is active, **When** the user taps a page entry, **Then** the Quran reader opens at that page.

---

### User Story 3 - Browse Quran by Juz, Hizb, and Rub' (Priority: P3)

A user taps the "Juz" (الأجزاء) tab. A structured list of the 30 Juz appears. Each Juz entry is expandable to reveal its 2 Hizbs. Each Hizb is expandable to reveal its 4 Rub' (quarter) entries. Tapping any Juz, Hizb, or Rub' entry navigates to the first page of that division.

**Why this priority**: Supports users who follow structured daily recitation plans (e.g., one Juz per day in Ramadan), a very common Islamic practice.

**Independent Test**: Switch to the Juz tab, verify 30 Juz entries, expand Juz 1 to see 2 Hizbs, expand Hizb 1 to see 4 Rub', tap Rub' 1 and verify the reader opens at the correct page.

**Acceptance Scenarios**:

1. **Given** the Juz tab is active, **When** it loads, **Then** 30 Juz entries are displayed, each labeled with its number and name (e.g., "الجزء الأول").
2. **Given** a Juz entry is shown, **When** the user taps the expand control, **Then** 2 Hizb entries appear beneath it.
3. **Given** a Hizb entry is shown, **When** the user taps the expand control, **Then** 4 Rub' entries appear (e.g., "الربع الأول", "النصف", "الربع الثالث", "الربع الأخير").
4. **Given** any Juz, Hizb, or Rub' entry, **When** the user taps its label to navigate, **Then** the Quran reader opens at the exact Mushaf page number where that division begins.
5. **Given** an expanded Juz or Hizb, **When** the user taps the collapse control, **Then** the child entries are hidden.

---

### Edge Cases

- What happens when the Quran data is still loading when the user switches tabs — the loading indicator should remain visible on the active tab.
- How does the Page tab display pages that contain content from multiple surahs — show the primary or first surah name for that page.
- What happens if the user taps a Juz/Hizb/Rub' entry whose start page mapping is unavailable — show an appropriate error message and do not navigate.
- Does the tab selection persist when the user navigates to a surah and presses back — the previously active tab should remain selected on return.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The Quran screen MUST display a tab bar with three tabs: Surah (السور), Page (الصفحات), and Juz (الأجزاء).
- **FR-002**: The Surah tab MUST be selected by default every time the Quran screen opens (tab state is not persisted across app restarts).
- **FR-003**: The Surah tab MUST display the same list of 114 surahs with the same card design and navigation behavior as the current screen.
- **FR-004**: The Page tab MUST display all 604 Madani Mushaf pages as a scrollable list.
- **FR-005**: Each page entry in the Page tab MUST show the page number and the name of the primary surah(s) present on that page.
- **FR-006**: Tapping a page entry MUST open the Quran reader at exactly that Mushaf page number.
- **FR-007**: The Juz tab MUST display all 30 Juz as an expandable list, all collapsed by default.
- **FR-008**: Each Juz MUST be expandable to reveal its 2 constituent Hizbs.
- **FR-009**: Each Hizb MUST be expandable to reveal its 4 constituent Rub' (quarter) entries.
- **FR-010**: Tapping any Juz, Hizb, or Rub' entry MUST open the Quran reader at the exact Mushaf page number where that division begins.
- **FR-011**: Tab labels MUST reflect the app's current locale — Arabic labels when the app is in Arabic, English labels when in English.
- **FR-012**: The selected tab MUST be visually distinguished from unselected tabs at all times.
- **FR-013**: Each tab MUST independently preserve its scroll position when the user switches between tabs.
- **FR-014**: Tab switching MUST be triggered by tapping tab labels only — horizontal swipe gestures between tabs are NOT supported.

### Key Entities

- **Juz**: One of 30 equal divisions of the Quran, identified by a number (1–30) and Arabic name. Each maps to a starting page in the Mushaf.
- **Hizb**: One of 2 halves within each Juz (60 total across the Quran). Each maps to a starting page.
- **Rub' (Quarter)**: One of 4 quarters within each Hizb (240 total). Each maps to a starting page. Also referred to as "parts" in user description.
- **Page**: One of 604 pages in the Madani Mushaf. Each page contains one or more ayat from one or more surahs.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can switch between any of the three tabs in under 1 second with no visible lag or reload.
- **SC-002**: All 114 surahs, all 604 pages, all 30 Juz with their 60 Hizbs and 240 Rub' are fully accessible through the respective tabs.
- **SC-003**: Tapping any surah, page, or Juz/Hizb/Rub' entry navigates to the correct location in the Quran reader without error in 100% of cases.
- **SC-004**: The tab bar and all content renders correctly in both Arabic (RTL) and English (LTR) locales with no layout breakage.
- **SC-005**: The Surah tab behavior is identical to the existing Quran screen — zero regression in existing navigation or display.

## Clarifications

### Session 2026-03-14

- Q: When tapping a Page, Juz, Hizb, or Rub' entry, what should the reader open at? → A: Open at the exact Mushaf page number (e.g., Hizb 3 starts on page 40 → open page 40).
- Q: Should users be able to swipe horizontally between tabs? → A: Tap tab labels only — no swipe gesture.
- Q: When the Juz tab loads, should any Juz be auto-expanded? → A: All 30 Juz collapsed by default — user manually expands.
- Q: Should the last active tab be remembered across app restarts? → A: Session-only — tab resets to Surah tab on every app launch.

## Assumptions

- The Quran reader already supports navigating directly to a specific page number (the existing Surah navigation uses `startPage` for this).
- Juz, Hizb, and Rub' page-start boundaries will be provided as static data (similar to `surah_static_data.dart`), as these are fixed Islamic reference values that never change.
- "Parts" in the user description refers to Rub' (الأرباع), the four quarters of each Hizb — the standard Islamic subdivision below Hizb level.
- The Page tab covers pages 1–604 of the Madani Mushaf, consistent with the existing `quran_pages.dart` data.
- The tab bar will use the app's existing visual theme (primary green accent, matching AppBar and card styling).
