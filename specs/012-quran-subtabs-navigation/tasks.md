# Tasks: Quran Screen Sub-Tabs Navigation

**Input**: Design documents from `specs/012-quran-subtabs-navigation/`
**Prerequisites**: plan.md ✓, spec.md ✓, research.md ✓, data-model.md ✓, contracts/ ✓, quickstart.md ✓

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.
**Tests**: Not requested — no test tasks generated.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)
- Exact file paths included in all descriptions

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Create the new static data file and localization keys that ALL three user stories depend on. Must complete before any story implementation begins.

- [x] T001 Extract Rub' page-start values from `quranCtrl.quranStops` by temporarily adding a debug log in `lib/screens/quran_screen.dart` initState to print the full list after QuranCtrl initializes, run the app once, capture the 240 values, then remove the debug log
- [x] T002 Create `lib/data/quran_divisions_data.dart` with three `const List<Map<String, dynamic>>` — `juzStaticData` (30 entries: `{juz, startPage}`), `hizbStaticData` (60 entries: `{hizb, juz, startPage}`), `rubStaticData` (240 entries: `{rub, hizb, startPage}`) — using values extracted in T001 and deriving Juz/Hizb starts from Rub' data per contracts/navigation-contract.md invariants
- [x] T003 [P] Add 7 localization keys to `lib/l10n/app_ar.arb`: `quranTabSurahs` → "السور", `quranTabPages` → "الصفحات", `quranTabJuz` → "الأجزاء", `quranPageLabel` → "الصفحة {number}", `quranJuzLabel` → "الجزء {number}", `quranHizbLabel` → "الحزب {number}", `quranRubLabel` → "{quarter}"
- [x] T004 [P] Add 7 matching localization keys to `lib/l10n/app_en.arb`: `quranTabSurahs` → "Surahs", `quranTabPages` → "Pages", `quranTabJuz` → "Juz", `quranPageLabel` → "Page {number}", `quranJuzLabel` → "Juz {number}", `quranHizbLabel` → "Hizb {number}", `quranRubLabel` → "{quarter}"
- [x] T005 Regenerate localization files by running `flutter gen-l10n` from repo root, confirming the 7 new keys appear in `lib/l10n/generated/app_localizations.dart`, `app_localizations_ar.dart`, and `app_localizations_en.dart`

**Checkpoint**: `quran_divisions_data.dart` exists and compiles; `flutter gen-l10n` succeeds with no errors; all 7 keys accessible via `AppLocalizations.of(context)`.

---

## Phase 2: Foundational (Tab Infrastructure)

**Purpose**: Wire the `DefaultTabController` and `TabBar` into `quran_screen.dart` so all three tab bodies have a home. Must complete before any user story implementation begins.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [x] T006 In `lib/screens/quran_screen.dart`, add `late TabController _tabController` plus `final ScrollController _surahScrollController = ScrollController()`, `_pageScrollController`, and `_juzScrollController` as fields on `_QuranScreenState`; initialize `_tabController = TabController(length: 3, vsync: this)` in `initState` (add `SingleTickerProviderStateMixin`); dispose all four controllers in `dispose()`
- [x] T007 In `lib/screens/quran_screen.dart`, update `_buildAppBar()` to add a `bottom: TabBar(controller: _tabController, ...)` using `AppConstants.primaryGreen` indicator, localized labels from `AppLocalizations` (quranTabSurahs, quranTabPages, quranTabJuz), `labelStyle`/`unselectedLabelStyle` matching the app's Amiri/Inter font convention, and `isScrollable: false`
- [x] T008 In `lib/screens/quran_screen.dart`, replace `_buildBody()` return value with a `TabBarView(controller: _tabController, physics: const NeverScrollableScrollPhysics(), children: [_SurahTabBody(...), const SizedBox(), const SizedBox()])` stub (placeholder `SizedBox` for US2 and US3 tabs, to be filled in later phases)

**Checkpoint**: App compiles and runs; Quran screen shows a 3-tab bar (Surahs / Pages / Juz); Surah tab placeholder shows blank body; tab-switching by tap works; swipe does NOT switch tabs.

---

## Phase 3: User Story 1 — Browse Quran by Surah (Priority: P1) 🎯 MVP

**Goal**: Wrap the existing surah list in the first tab body with full keep-alive and scroll preservation, producing an identical UX to the pre-feature Quran screen.

**Independent Test**: Open Quran screen → Surah tab is active → 114 surah cards appear → tap any surah → reader opens as before → back → scroll position preserved. (quickstart.md Step 1, Step 3)

### Implementation for User Story 1

- [x] T009 [US1] In `lib/screens/quran_screen.dart`, create private class `_SurahTabBody extends StatefulWidget` with constructor accepting `surahs`, `isLoading`, `error`, `scrollController`, and `onRetry` callback; implement `_SurahTabBodyState` with `AutomaticKeepAliveClientMixin` (override `wantKeepAlive = true`), calling `super.build(context)` first; move the existing `_buildSurahList`, `_buildSurahCard`, `_navigateToSurah`, `_buildInstantRoute`, and error/loading body logic into this class
- [x] T010 [US1] In `lib/screens/quran_screen.dart`, replace the first `SizedBox()` placeholder in `TabBarView` with `_SurahTabBody(surahs: _surahs, isLoading: _isLoading, error: _error, scrollController: _surahScrollController, onRetry: _loadSurahs)` and confirm `setState` calls in `_loadSurahs` still trigger a rebuild of `_SurahTabBody`

**Checkpoint**: User Story 1 fully functional. Surah tab is active by default, shows 114 surahs, navigation works, scroll position preserved, error/retry still works. Zero regression from pre-feature behavior.

---

## Phase 4: User Story 2 — Browse Quran by Page Number (Priority: P2)

**Goal**: Implement the Page tab showing all 604 Madani Mushaf pages. Each entry displays the page number and primary surah name; tapping opens the reader at that exact page.

**Independent Test**: Tap Pages tab → 604 entries visible → each shows page number and surah name → tap page 1 → reader opens at Al-Fatiha page → tap page 604 → reader opens at last page. (quickstart.md Steps 2, 4)

### Implementation for User Story 2

- [x] T011 [US2] In `lib/screens/quran_screen.dart`, add imports for `quran_pages.dart` and `surah_static_data.dart` at the top of the file; build a `_pageEntries` getter or computed list that maps each key in `quranPageBoundaries` to a record of `{pageNumber, primarySurahId, surahNameAr, surahNameEn}` by looking up the first entry's surah in `surahStaticData`
- [x] T012 [US2] In `lib/screens/quran_screen.dart`, create private class `_PageTabBody extends StatefulWidget` with constructor accepting `scrollController`; implement `_PageTabBodyState` with `AutomaticKeepAliveClientMixin`; build a `ListView.builder` with `itemCount: 604`, rendering a `ListTile` (or custom container) per page showing page number on the leading side and surah name (AR when `LocaleHelper.isArabic`, EN otherwise) as the title, styled consistently with the app's card design
- [x] T013 [US2] In `_PageTabBody`, add `onTap` on each page entry that calls `HapticFeedback.lightImpact()` then `Navigator.of(context).push(_buildInstantRoute(SurahScreen(pageNumber: entry.pageNumber)))` in `lib/screens/quran_screen.dart`; extract or duplicate `_buildInstantRoute` as a top-level utility or pass it via constructor
- [x] T014 [US2] In `lib/screens/quran_screen.dart`, replace the second `SizedBox()` placeholder in `TabBarView` with `_PageTabBody(scrollController: _pageScrollController)`

**Checkpoint**: User Story 2 fully functional. Pages tab shows 604 entries; each shows correct page number and surah name; tapping any entry opens the reader at the exact page; scroll position preserved when switching tabs.

---

## Phase 5: User Story 3 — Browse Quran by Juz, Hizb, and Rub' (Priority: P3)

**Goal**: Implement the Juz tab as a 3-level expandable tree: 30 Juz → 2 Hizbs each → 4 Rub' each. All levels start collapsed. Tapping any Rub' opens the reader at the exact start page.

**Independent Test**: Tap Juz tab → 30 collapsed Juz entries → expand Juz 1 → 2 Hizb entries → expand Hizb 1 → 4 Rub' entries with labels الربع الأول, النصف, الربع الثالث, الربع الأخير → tap Rub' 1 → reader opens at page 1. (quickstart.md Steps 2, 5, 6)

### Implementation for User Story 3

- [x] T015 [US3] In `lib/screens/quran_screen.dart`, add import for `lib/data/quran_divisions_data.dart`; define a helper function `_rubLabel(int localIndex)` that returns the Rub' label string based on `localIndex % 4`: 0 → `AppLocalizations.of(context).quranRubLabel("الربع الأول")` (or the EN equivalent), 1 → "النصف"/"Half", 2 → "الربع الثالث"/"Third Quarter", 3 → "الربع الأخير"/"Last Quarter" — respecting `LocaleHelper.isArabic`
- [x] T016 [US3] In `lib/screens/quran_screen.dart`, create private class `_JuzTabBody extends StatefulWidget` with constructor accepting `scrollController`; implement `_JuzTabBodyState` with `AutomaticKeepAliveClientMixin`; build outer `ListView.builder(itemCount: 30)` using `juzStaticData`; each item is an `ExpansionTile(initiallyExpanded: false, title: Text(juzLabel))` styled with the app's green accent and Amiri/Inter fonts
- [x] T017 [US3] In `_JuzTabBody`, add Hizb level: within each Juz `ExpansionTile.children`, build 2 child `ExpansionTile` widgets sourced from `hizbStaticData` where `hizb['juz'] == juzNumber`, each `initiallyExpanded: false`, title showing the Hizb label (using `QuranLibrary.allHizb[hizbIndex]` for Arabic name or localized `quranHizbLabel`) in `lib/screens/quran_screen.dart`
- [x] T018 [US3] In `_JuzTabBody`, add Rub' level: within each Hizb `ExpansionTile.children`, build 4 `ListTile` widgets from `rubStaticData` where `rub['hizb'] == hizbNumber`, with `title: Text(_rubLabel(localRubIndex))` and `onTap` calling `HapticFeedback.lightImpact()` then `Navigator.of(context).push(_buildInstantRoute(SurahScreen(pageNumber: rub['startPage'])))` in `lib/screens/quran_screen.dart`
- [x] T019 [US3] In `lib/screens/quran_screen.dart`, replace the third `SizedBox()` placeholder in `TabBarView` with `_JuzTabBody(scrollController: _juzScrollController)`

**Checkpoint**: User Story 3 fully functional. Juz tab shows 30 collapsed entries; each expands to 2 Hizbs; each Hizb expands to 4 Rub'; tapping any Rub' opens reader at correct page; scroll position preserved between tab switches.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: RTL validation, locale verification, and full acceptance test run.

- [x] T020 [P] Verify RTL layout in `lib/screens/quran_screen.dart` — switch app to Arabic, confirm tab bar labels show السور، الصفحات، الأجزاء with correct right-to-left rendering; confirm Juz tree labels align correctly; confirm page entries show Arabic surah names
- [x] T021 [P] Verify localization fallback — switch app to English, confirm tab labels show Surahs / Pages / Juz, Rub' labels show "First Quarter" / "Half" / "Third Quarter" / "Last Quarter", page entries show English surah names
- [ ] T022 Execute all 8 verification steps in `specs/012-quran-subtabs-navigation/quickstart.md` and record pass/fail for each of the 5 success criteria (SC-001 through SC-005)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies — T003 and T004 can start immediately in parallel; T001 must precede T002; T005 depends on T003 + T004
- **Foundational (Phase 2)**: Depends on Phase 1 completion — BLOCKS all user stories
- **User Story 1 (Phase 3)**: Depends on Phase 2 — no dependency on US2 or US3
- **User Story 2 (Phase 4)**: Depends on Phase 2 — no dependency on US1 or US3
- **User Story 3 (Phase 5)**: Depends on Phase 2 — no dependency on US1 or US2
- **Polish (Phase 6)**: Depends on all desired stories complete

### User Story Dependencies

- **US1 (P1)**: Depends on Phase 2 only — independently testable
- **US2 (P2)**: Depends on Phase 2 only — independently testable
- **US3 (P3)**: Depends on Phase 2 only — independently testable

### Within Each User Story

- Models/data before rendering (T011 before T012 for US2; T015 before T016 for US3)
- Rendering before wiring into `TabBarView` (last task in each story)
- All tasks in a story target the same file (`quran_screen.dart`) — no within-story parallelism

### Parallel Opportunities

- T003 and T004 (ARB file additions) can run in parallel — different files
- T020 and T021 (locale checks) can run in parallel — independent verification
- US1, US2, and US3 phases can run in parallel across developers once Phase 2 is complete (different widget classes within the same file — coordinate to avoid merge conflicts)

---

## Parallel Example: Phase 1 Setup

```
Parallel group A (no dependencies):
  Task T003: Add Arabic localization keys to lib/l10n/app_ar.arb
  Task T004: Add English localization keys to lib/l10n/app_en.arb

Sequential after parallel group A:
  Task T005: Run flutter gen-l10n (depends on T003 + T004)

Sequential prerequisite for T002:
  Task T001: Extract Rub' page values (must run first)
  Task T002: Create quran_divisions_data.dart (depends on T001)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (T001–T005)
2. Complete Phase 2: Foundational (T006–T008) — tab bar visible with stubs
3. Complete Phase 3: User Story 1 (T009–T010)
4. **STOP and VALIDATE**: Surah tab works identically to pre-feature; quickstart Step 1
5. Ship/demo if needed — the screen is functional with one tab

### Incremental Delivery

1. Setup (T001–T005) + Foundational (T006–T008) → Tab shell visible
2. US1 (T009–T010) → Surah tab live → quickstart Steps 1, 3 pass → **MVP**
3. US2 (T011–T014) → Page tab live → quickstart Steps 2, 4 pass
4. US3 (T015–T019) → Juz tab live → quickstart Steps 2, 5, 6 pass
5. Polish (T020–T022) → Full acceptance validation

### Parallel Team Strategy

With two developers after Phase 2 completes:
- Developer A: User Story 2 (Page tab — T011–T014)
- Developer B: User Story 3 (Juz tab — T015–T019)
- Coordinate on `quran_screen.dart` to avoid merge conflicts (work in separate methods/classes)

---

## Notes

- All implementation targets `lib/screens/quran_screen.dart` for story tasks — single-file approach per plan.md
- `_SurahTabBody`, `_PageTabBody`, `_JuzTabBody` are private widget classes within the same file
- `quran_divisions_data.dart` contains only `const` data — zero runtime overhead
- `AutomaticKeepAliveClientMixin` is required on all three tab body states for scroll preservation (FR-013)
- `NeverScrollableScrollPhysics` on `TabBarView` enforces tap-only switching (FR-014)
- Rub' labels are purely presentational strings — no localization key needed for the 4 fixed Arabic labels used in AR mode; EN labels via `quranRubLabel` key
- Stop at any checkpoint to validate the story independently before proceeding
