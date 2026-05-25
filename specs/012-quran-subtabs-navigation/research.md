# Research: Quran Screen Sub-Tabs Navigation

**Branch**: `012-quran-subtabs-navigation`
**Date**: 2026-03-14

---

## R-001: SurahScreen Navigation API

**Decision**: Use `SurahScreen(pageNumber: int)` for all page/Juz/Hizb/Rub' navigation.

**Rationale**: `SurahScreen` (`lib/screens/surah_screen_new.dart`) already accepts three optional parameters: `surahNumber`, `pageNumber`, and `ayahUQNum`. When `pageNumber` is provided (and > 0), it takes precedence over `surahNumber`. This directly satisfies the clarified requirement that Page/Juz/Hizb/Rub' navigation must open the reader at the exact Mushaf page number.

**Alternatives Considered**:
- `QuranLibrary().jumpToPage(page)` — only works inside a running `QuranLibraryScreen` (routes within the library's internal page controller); not applicable for `Navigator.push` from `quran_screen.dart`.
- `QuranLibrary().jumpToJoz/jumpToHizb()` — same constraint; also requires QuranCtrl to be initialized.

---

## R-002: Juz / Hizb / Rub' Page Boundary Data

**Decision**: Create a new static data file `lib/data/quran_divisions_data.dart` containing the Mushaf page start numbers for all 30 Juz, 60 Hizb, and 240 Rub' (hizbQuarter) entries.

**Rationale**: These are well-known, immutable Islamic reference values (Madani Mushaf). The existing project already uses this pattern (`surah_static_data.dart`, `quran_pages.dart`). Static data avoids any dependency on `QuranCtrl` being initialized at the time the Juz tab is rendered — QuranCtrl is a GetX controller initialized lazily inside `QuranLibraryScreen`, which is not open when the user is browsing the Quran index.

**Source for page boundaries**: The `quran_library` package exposes `quranCtrl.quranStops` (an `RxList<int>` of 240 page numbers, one per Rub') and `ayah.hizb` (the hizbQuarter/Rub' number 1–240 stored per ayah). The Rub' → page mapping can be derived at build time from the library's own database.

**Derivation rules**:
- Rub' `r` (1–240): `quranStops[r - 1]` (0-based index)
- Hizb `h` (1–60): starts at Rub' `(h - 1) * 4 + 1`
- Juz `j` (1–30): starts at Rub' `(j - 1) * 8 + 1`

**Alternatives Considered**:
- Runtime lookup via `QuranCtrl.state.allAyahs` — requires controller initialization; adds async dependency to a synchronous list render.
- Reuse `QuranLibrary().jumpToHizb()` navigation — works inside the reader but does not return a page number for use with `SurahScreen`.

---

## R-003: Existing Juz/Hizb Widget in quran_library

**Decision**: Do NOT reuse `_JozzList` from `quran_library`. Build a new Juz tab widget in `lib/screens/quran_screen.dart`.

**Rationale**: `_JozzList` (in `packages/quran_library/.../tabs/index_tab_widget.dart`) is a private widget (`_` prefix) that uses `QuranLibrary().jumpToHizb()` for navigation (reader-internal routing), has only 2 levels (Juz → Hizb, no Rub'), and auto-expands the current Juz. Our requirement is 3 levels (Juz → Hizb → Rub'), all collapsed by default, with `Navigator.push(SurahScreen(pageNumber: ...))` navigation. The quran_library's `allJoz` and `allHizb` name lists **can** be reused since they are public static getters on `QuranLibrary`.

**Alternatives Considered**:
- Expose `_JozzList` as public — requires modifying the package; undesirable for a nested dependency.
- Add Rub' support to `_JozzList` — same concern plus out of scope for that widget's purpose.

---

## R-004: Tab Bar Implementation Pattern

**Decision**: Use Flutter's built-in `DefaultTabController` + `TabBar` + `TabBarView` with `physics: NeverScrollableScrollPhysics()` on the `TabBarView`.

**Rationale**: The spec requires tap-only tab switching (no swipe). `NeverScrollableScrollPhysics` on `TabBarView` disables horizontal swipe while still allowing the tab label taps to work. This is the Flutter-idiomatic solution and requires zero third-party packages. The existing `_IndexTab` widget inside `quran_library` uses this exact pattern (`DefaultTabController` + `TabBar` + `TabBarView`), confirming it is already used in this codebase.

**Alternatives Considered**:
- Manual `TabController` with `SingleTickerProviderStateMixin` — more boilerplate with no benefit for this use case.
- Third-party tab packages — no justification; Flutter's built-in covers all requirements.

---

## R-005: Page Tab Data Source

**Decision**: Derive Page tab list from the existing `lib/data/quran_pages.dart` (`quranPageBoundaries` map) combined with `lib/data/surah_static_data.dart` for surah name lookups.

**Rationale**: `quranPageBoundaries` already maps every page (1–604) to a list of `{surah, startAya, endAya}` entries. The primary surah for a page is the surah of the first entry. Surah Arabic/English names come from `surahStaticData`. No new data files needed for the Page tab.

**Alternatives Considered**:
- QuranCtrl lookup at runtime — same initialization concern as R-002.
- Hardcoded surah-per-page lookup — redundant with existing `quranPageBoundaries`.

---

## R-006: Scroll Position Preservation (FR-013)

**Decision**: Wrap each tab's content in its own `ScrollController` stored in the `_QuranScreenState`, and pass them explicitly to the respective `ListView.builder`.

**Rationale**: Flutter's `TabBarView` does not preserve scroll position between tab switches by default unless the child widget is kept alive. Using `AutomaticKeepAliveClientMixin` on each tab's sub-widget is the recommended Flutter approach for keeping tab content alive (and thus scroll position) without rebuilding on every tab switch.

**Alternatives Considered**:
- `PageStorageKey` — works for `ListView` but less reliable with nested state.
- `IndexedStack` — keeps all tabs alive but renders all simultaneously, wasting resources for a 604-item list.

---

## R-007: Localization

**Decision**: Add new localization keys for the three tab labels to `lib/l10n/app_ar.arb` and `lib/l10n/app_en.arb`, then regenerate via `flutter gen-l10n`.

**Keys needed**:
- `quranTabSurahs` — "السور" / "Surahs"
- `quranTabPages` — "الصفحات" / "Pages"
- `quranTabJuz` — "الأجزاء" / "Juz"
- `quranPageLabel` — "الصفحة {number}" / "Page {number}"
- `quranJuzLabel` — "الجزء {number}" / "Juz {number}"
- `quranHizbLabel` — "الحزب {number}" / "Hizb {number}"
- `quranRubLabel` — "الربع {number}" / "Rub' {number}"

**Rationale**: Consistent with the existing internationalization pattern used throughout the app (`LocaleHelper.isArabic` checks and ARB files).
