# Implementation Plan: Quran Screen Sub-Tabs Navigation

**Branch**: `012-quran-subtabs-navigation` | **Date**: 2026-03-14 | **Spec**: [spec.md](spec.md)
**Input**: Feature specification from `specs/012-quran-subtabs-navigation/spec.md`

## Summary

Add three navigation tabs (Surah, Page, Juz) to `quran_screen.dart`. The Surah tab preserves existing behavior. The Page tab lists all 604 Madani Mushaf pages using existing static data. The Juz tab provides a 3-level expandable tree (Juz → Hizb → Rub') backed by a new static data file. All navigation targets open the existing `SurahScreen` at the exact Mushaf page number. Tab switching is tap-only with independent scroll preservation per tab.

## Technical Context

**Language/Version**: Dart ^3.10.4 / Flutter 3.13+
**Primary Dependencies**: Flutter (Material) — `DefaultTabController`, `TabBar`, `TabBarView`; `quran_library` (internal package) for `QuranLibrary.allJoz`, `QuranLibrary.allHizb` name lists
**Storage**: N/A — static data only; no new persistence
**Testing**: flutter_test (manual widget verification per quickstart.md)
**Target Platform**: Android + iOS (Flutter cross-platform; single implementation)
**Project Type**: Mobile app (Flutter)
**Performance Goals**: Tab switch and list render < 1 second (SC-001); 604-item Page list rendered via `ListView.builder` (lazy)
**Constraints**: No swipe gesture between tabs (FR-014); Surah tab default on every launch (FR-002); all tab states session-only
**Scale/Scope**: 114 surahs, 604 pages, 30 Juz, 60 Hizb, 240 Rub' — all static, zero network calls

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Notes |
|-----------|--------|-------|
| I. Specification-First Delivery | ✅ PASS | spec.md complete with clarifications; plan in progress |
| II. Reliability and Safety for Background Recovery | ✅ N/A | Pure UI feature; no background services affected |
| III. Security and Operator Control | ✅ N/A | No privileged operations; no auth/data modification |
| IV. Observability and Measurable Outcomes | ✅ PASS | SC-003 defines navigation accuracy (100%); verified via quickstart.md acceptance steps |
| V. Cross-Platform Consistency | ✅ PASS | Flutter handles both Android + iOS in one codebase; no platform-specific deviations required |

**Additional Constraints**:
- No new external dependencies introduced — ✅
- No background service runtime changes — ✅
- Existing `quran_library` package used as-is (no modification) — ✅

**Post-Design Re-check**: All principles still pass. No violations to justify.

## Project Structure

### Documentation (this feature)

```text
specs/012-quran-subtabs-navigation/
├── plan.md                          # This file
├── research.md                      # Phase 0 output
├── data-model.md                    # Phase 1 output
├── quickstart.md                    # Phase 1 output
├── contracts/
│   └── navigation-contract.md       # Phase 1 output
└── tasks.md                         # Phase 2 output (/speckit.tasks)
```

### Source Code

```text
lib/
├── data/
│   ├── surah_static_data.dart       # Existing — unchanged
│   ├── quran_pages.dart             # Existing — read-only (Page tab data)
│   └── quran_divisions_data.dart    # NEW — Juz/Hizb/Rub' page-start mappings
├── screens/
│   └── quran_screen.dart            # MODIFIED — add TabController + 3 tab bodies
└── l10n/
    ├── app_ar.arb                   # MODIFIED — add 7 new localization keys
    ├── app_en.arb                   # MODIFIED — add 7 new localization keys
    └── generated/
        ├── app_localizations.dart          # REGENERATED
        ├── app_localizations_ar.dart       # REGENERATED
        └── app_localizations_en.dart       # REGENERATED
```

**Structure Decision**: Single-file modification approach. The three tab body widgets (`_SurahTab`, `_PageTab`, `_JuzTab`) are implemented as private widget classes within `quran_screen.dart`, consistent with how the existing screen composes `_buildSurahList`, `_buildSurahCard`, etc. No new screen files needed.

## Complexity Tracking

No constitution violations. Table not applicable.

---

## Phase 0: Research

All unknowns resolved. See [research.md](research.md) for full decisions and rationale.

**Key decisions**:
- R-001: Navigate via `SurahScreen(pageNumber: int)` — existing API supports exact page
- R-002: New `quran_divisions_data.dart` with hardcoded Juz/Hizb/Rub' page boundaries
- R-003: Build new Juz tab widget; reuse `QuranLibrary.allJoz`/`allHizb` for names only
- R-004: `DefaultTabController` + `NeverScrollableScrollPhysics` for tap-only tabs
- R-005: Page tab data from existing `quranPageBoundaries` + `surahStaticData`
- R-006: `AutomaticKeepAliveClientMixin` per tab sub-widget for scroll preservation
- R-007: 7 new ARB localization keys for tab/entry labels

---

## Phase 1: Design & Contracts

### Data Model

See [data-model.md](data-model.md).

**New data file**: `lib/data/quran_divisions_data.dart`
- `juzStaticData`: 30 entries `{juz, startPage}`
- `hizbStaticData`: 60 entries `{hizb, juz, startPage}`
- `rubStaticData`: 240 entries `{rub, hizb, startPage}`

**Extended state** in `_QuranScreenState`:
- `_tabController`: `TabController` (length: 3, initialIndex: 0)
- `_surahScrollController`, `_pageScrollController`, `_juzScrollController`: `ScrollController`

### Interface Contracts

See [contracts/navigation-contract.md](contracts/navigation-contract.md).

**5 contracts defined**:
1. `QuranScreen → SurahScreen(pageNumber)` — page-exact navigation
2. `QuranScreen → quran_divisions_data` — static Juz/Hizb/Rub' data shape
3. `QuranScreen → quran_pages.dart` — page-to-surah lookup
4. Tab bar visual contract — order, labels, default, indicator
5. Juz tab expand/collapse UX contract — tree structure and tap semantics

### Implementation Architecture

#### `quran_screen.dart` Changes

```
_QuranScreenState
  + _tabController: TabController
  + _surahScrollController, _pageScrollController, _juzScrollController

  build()
    └── Scaffold
          ├── AppBar (unchanged + TabBar added below title)
          └── TabBarView (NeverScrollableScrollPhysics)
                ├── [0] _SurahTabBody (existing list, wrapped with KeepAlive)
                ├── [1] _PageTabBody  (new, KeepAlive)
                └── [2] _JuzTabBody   (new, KeepAlive)

_SurahTabBody (AutomaticKeepAliveClientMixin)
  - Renders existing surah card list
  - Uses _surahScrollController

_PageTabBody (AutomaticKeepAliveClientMixin)
  - ListView.builder, 604 items from quranPageBoundaries
  - Each item: page number + primary surah name (AR/EN)
  - onTap: Navigator.push(SurahScreen(pageNumber: page))
  - Uses _pageScrollController

_JuzTabBody (AutomaticKeepAliveClientMixin)
  - ListView.builder, 30 Juz items from juzStaticData
  - Each Juz: ExpansionTile (all collapsed by default)
    - children: 2 Hizb ExpansionTiles
      - each: 4 Rub' ListTiles
        - onTap: Navigator.push(SurahScreen(pageNumber: rub.startPage))
  - Uses _juzScrollController
```

#### `quran_divisions_data.dart`

Populated with the 240 known Rub' page-start values for the Madani Mushaf (standard, immutable reference).

Rub' label cycling (0-based local index within a Hizb):
```
0 → "الربع الأول"  / "First Quarter"
1 → "النصف"        / "Half"
2 → "الربع الثالث" / "Third Quarter"
3 → "الربع الأخير" / "Last Quarter"
```

#### Localization Keys (7 new keys)

| Key | Arabic | English |
|-----|--------|---------|
| `quranTabSurahs` | السور | Surahs |
| `quranTabPages` | الصفحات | Pages |
| `quranTabJuz` | الأجزاء | Juz |
| `quranPageLabel` | الصفحة {number} | Page {number} |
| `quranJuzLabel` | الجزء {number} | Juz {number} |
| `quranHizbLabel` | الحزب {number} | Hizb {number} |
| `quranRubLabel` | الربع {quarter} | {quarter} |

### Quickstart

See [quickstart.md](quickstart.md) — 8 verification steps covering all 5 success criteria.

---

## Implementation Task Summary

> Full task breakdown via `/speckit.tasks`

| # | Task | File(s) | Dependency |
|---|------|---------|------------|
| 1 | Create `quran_divisions_data.dart` with Juz/Hizb/Rub' data | `lib/data/quran_divisions_data.dart` | None |
| 2 | Add localization keys to ARB files + regenerate | `lib/l10n/*.arb`, generated | None |
| 3 | Refactor `quran_screen.dart`: add TabController, scroll controllers, dispose | `lib/screens/quran_screen.dart` | None |
| 4 | Add TabBar to AppBar in `quran_screen.dart` | `lib/screens/quran_screen.dart` | Task 3 |
| 5 | Wrap existing surah list as `_SurahTabBody` with KeepAlive | `lib/screens/quran_screen.dart` | Task 3 |
| 6 | Implement `_PageTabBody` (604 pages list) | `lib/screens/quran_screen.dart` | Tasks 1, 2 |
| 7 | Implement `_JuzTabBody` (expandable Juz/Hizb/Rub' tree) | `lib/screens/quran_screen.dart` | Tasks 1, 2 |
| 8 | Wire `TabBarView` with 3 tab bodies + `NeverScrollableScrollPhysics` | `lib/screens/quran_screen.dart` | Tasks 4–7 |
| 9 | Manual acceptance testing per quickstart.md | — | Task 8 |
