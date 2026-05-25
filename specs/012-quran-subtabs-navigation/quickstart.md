# Quickstart: Quran Screen Sub-Tabs Navigation

**Branch**: `012-quran-subtabs-navigation`
**Date**: 2026-03-14

---

## Prerequisites

- Flutter SDK installed and `flutter doctor` passes
- Project dependencies installed: `flutter pub get`
- Device or emulator running

---

## Verification Steps

Run these steps after implementation to verify the feature against acceptance criteria.

### Step 1 — Default Tab (SC-005 / FR-002)

1. Launch the app
2. Navigate to the Quran screen
3. **Verify**: The Surah tab is active (highlighted) by default
4. **Verify**: 114 surah cards are visible in a scrollable list
5. **Verify**: Tapping any surah opens the reader — identical to behavior before this feature

### Step 2 — Tab Switching Speed (SC-001 / FR-014)

1. On the Surah tab, tap the "Pages" tab label
2. **Verify**: The Page list appears immediately (< 1 second, no visible loading spinner)
3. Tap the "Juz" tab label
4. **Verify**: The Juz list appears immediately
5. Tap the "Surahs" tab label
6. **Verify**: Returns to surah list immediately
7. Try swiping horizontally on any tab
8. **Verify**: Swipe does NOT switch tabs

### Step 3 — Scroll Preservation (FR-013)

1. On the Surah tab, scroll down to Al-Baqarah (surah 2, near the top)
2. Switch to the Page tab, scroll down to page 100
3. Switch to the Juz tab
4. Switch back to the Page tab
5. **Verify**: Page tab is still scrolled to page 100
6. Switch back to the Surah tab
7. **Verify**: Surah tab scroll position is preserved

### Step 4 — Page Tab (FR-004 / FR-005 / FR-006)

1. Tap the "Pages" tab
2. **Verify**: 604 page entries are listed
3. **Verify**: Each entry shows the page number and a surah name
4. Tap page entry "1"
5. **Verify**: Reader opens at page 1 (Al-Fatiha)
6. Return to Quran screen → Pages tab
7. Tap page entry "604"
8. **Verify**: Reader opens at page 604 (last page of An-Nas)
9. Tap a mid-range page (e.g., page 300)
10. **Verify**: Reader opens at the correct page

### Step 5 — Juz Tab Structure (FR-007 / FR-008 / FR-009)

1. Tap the "Juz" tab
2. **Verify**: 30 Juz entries are shown, all collapsed
3. Tap Juz 1 to expand
4. **Verify**: 2 Hizb entries appear (Hizb 1, Hizb 2)
5. Tap Hizb 1 to expand
6. **Verify**: 4 Rub' entries appear labeled: الربع الأول, النصف, الربع الثالث, الربع الأخير
7. Tap Juz 1 again to collapse
8. **Verify**: Hizb and Rub' entries are hidden

### Step 6 — Juz/Hizb/Rub' Navigation (FR-010)

1. Expand Juz 1 → Hizb 1 → tap الربع الأول
2. **Verify**: Reader opens at page 1
3. Return → expand Juz 2 → tap Hizb 3
4. **Verify**: Reader opens at the correct start page for Hizb 3
5. Return → expand Juz 30 → Hizb 60 → tap الربع الأخير (Rub' 240)
6. **Verify**: Reader opens near the end of the Quran (page ~604)

### Step 7 — Tab Reset on App Restart (FR-002)

1. Navigate to the Page tab or Juz tab
2. Close and reopen the app
3. Navigate to the Quran screen
4. **Verify**: Surah tab is active by default (not the previously active tab)

### Step 8 — Locale Switch (FR-011 / SC-004)

1. Change app language to Arabic
2. Navigate to Quran screen
3. **Verify**: Tab labels show Arabic: السور، الصفحات، الأجزاء
4. **Verify**: Layout is RTL (tabs ordered right-to-left in RTL context)
5. Change language back to English
6. **Verify**: Tab labels show English: Surahs, Pages, Juz

---

## Acceptance Criteria Summary

| Criterion | Test Step | Pass Condition |
|-----------|-----------|----------------|
| SC-001: Tab switch < 1s | Step 2 | Immediate, no spinner |
| SC-002: All entries accessible | Steps 4, 5 | 604 pages, 30 Juz, 60 Hizb, 240 Rub' |
| SC-003: Navigation correct | Steps 4, 6 | Opens exact Mushaf page |
| SC-004: Locale support | Step 8 | Labels correct, layout correct |
| SC-005: No regression | Step 1 | Surah navigation unchanged |
