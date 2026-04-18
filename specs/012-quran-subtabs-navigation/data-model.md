# Data Model: Quran Screen Sub-Tabs Navigation

**Branch**: `012-quran-subtabs-navigation`
**Date**: 2026-03-14

---

## Existing Entities (Read-Only)

These entities already exist in the project and are consumed but not modified by this feature.

### SurahInfo (`lib/models/surah_info.dart`)

| Field | Type | Description |
|-------|------|-------------|
| id | int | Surah number 1–114 |
| nameAr | String | Arabic name |
| nameEn | String | English name |
| verseCount | int | Number of ayat |
| type | String | 'meccan' or 'medinan' |
| startPage | int | First Mushaf page (1–604) |

**Used by**: Surah tab (unchanged from current implementation).

---

### QuranPageEntry (derived from `lib/data/quran_pages.dart`)

Not a class — derived at build time from `quranPageBoundaries`:

```
quranPageBoundaries: Map<int, List<Map<String, int>>>
  key   = pageNumber (1–604)
  value = [{surah: int, startAya: int, endAya: int}, ...]
```

**Page tab display** uses:
- `pageNumber` (the map key)
- `surahId` = `value.first['surah']` (primary surah on the page)
- `surahNameAr` / `surahNameEn` = looked up from `surahStaticData` by `surahId`

---

## New Entity: QuranDivision (`lib/data/quran_divisions_data.dart`)

Static data file containing page-start mappings for all Juz, Hizb, and Rub' divisions.

### JuzEntry

| Field | Type | Description |
|-------|------|-------------|
| juzNumber | int | 1–30 |
| nameAr | String | Arabic name e.g. "الجزء الأول" (derived from `QuranLibrary.allJoz`) |
| startPage | int | Mushaf page where this Juz begins |

### HizbEntry

| Field | Type | Description |
|-------|------|-------------|
| hizbNumber | int | 1–60 (global hizb index) |
| juzNumber | int | Parent Juz (1–30); `hizbNumber = (juzNumber-1)*2 + localIndex` |
| nameAr | String | Arabic name e.g. "الحزب الأول" (derived from `QuranLibrary.allHizb`) |
| startPage | int | Mushaf page where this Hizb begins |

### RubEntry (Rub' al-Hizb / Quarter)

| Field | Type | Description |
|-------|------|-------------|
| rubNumber | int | 1–240 (global rub' index, = hizbQuarter in AyahModel) |
| hizbNumber | int | Parent Hizb (1–60); `rubNumber = (hizbNumber-1)*4 + localIndex` |
| label | String | One of: "الربع الأول" / "النصف" / "الربع الثالث" / "الربع الأخير" |
| startPage | int | Mushaf page where this Rub' begins |

**Derivation of startPage values**:
- Source: `quranCtrl.quranStops` (populated list of 240 page numbers, 0-indexed)
- Formula: `rubEntry.startPage = quranStops[rubNumber - 1]`
- Rub' labels cycle: index mod 4 → 0="الربع الأول", 1="النصف", 2="الربع الثالث", 3="الربع الأخير"

**Note**: These values will be hardcoded as a `const List` in `quran_divisions_data.dart` (same pattern as `surah_static_data.dart`). They are immutable Islamic reference values for the Madani Mushaf and never change.

---

## State Model: `_QuranScreenState`

The `QuranScreen` widget state will be extended to hold tab controller and scroll controllers.

| Field | Type | Purpose |
|-------|------|---------|
| `_tabController` | `TabController` | Controls active tab (0=Surah, 1=Page, 2=Juz) |
| `_surahScrollController` | `ScrollController` | Preserves Surah tab scroll position |
| `_pageScrollController` | `ScrollController` | Preserves Page tab scroll position |
| `_juzScrollController` | `ScrollController` | Preserves Juz tab scroll position |
| `_surahs` | `List<SurahInfo>` | Existing surah list (unchanged) |
| `_isLoading` | `bool` | Existing loading flag (unchanged) |
| `_error` | `String?` | Existing error state (unchanged) |

**Tab index mapping**:
- 0 → Surah tab
- 1 → Page tab
- 2 → Juz tab

**Default tab**: 0 (Surah) — resets every app launch (session-only, not persisted).

---

## Validation Rules

- `pageNumber` passed to `SurahScreen` MUST be in range 1–604 inclusive.
- `juzNumber` MUST be in range 1–30.
- `hizbNumber` MUST be in range 1–60.
- `rubNumber` MUST be in range 1–240.
- All `startPage` values in `quran_divisions_data.dart` MUST be in range 1–604.
- Tab controller MUST be disposed in `dispose()` alongside scroll controllers.
