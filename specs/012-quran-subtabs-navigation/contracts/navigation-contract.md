# UI Contract: Quran Screen Sub-Tabs Navigation

**Branch**: `012-quran-subtabs-navigation`
**Date**: 2026-03-14

This document defines the contracts between the new Quran screen tab structure and the existing system components it integrates with.

---

## Contract 1: QuranScreen → SurahScreen (Page Navigation)

**Direction**: `QuranScreen` calls `SurahScreen`
**Trigger**: User taps a Page entry, or any Juz/Hizb/Rub' entry

### Call Contract

```
SurahScreen(pageNumber: int)
  Precondition:  pageNumber ∈ [1, 604]
  Postcondition: Reader opens at exactly Mushaf page `pageNumber`
  Error case:    pageNumber out of range → SurahScreen defaults to page 1 (existing behavior)
```

### Call Contract (Surah tab — unchanged)

```
SurahScreen(surahNumber: int)
  Precondition:  surahNumber ∈ [1, 114]
  Postcondition: Reader opens at first page of that surah
  Change:        None — existing behavior preserved
```

---

## Contract 2: QuranScreen → quran_divisions_data (Static Data)

**Direction**: `QuranScreen` reads from `lib/data/quran_divisions_data.dart`

### Data Shape

```dart
// lib/data/quran_divisions_data.dart

/// List of 30 Juz entries, index 0 = Juz 1
const List<Map<String, dynamic>> juzStaticData = [
  {'juz': 1, 'startPage': 1},
  {'juz': 2, 'startPage': 22},
  // ... 28 more
];

/// List of 60 Hizb entries, index 0 = Hizb 1
const List<Map<String, dynamic>> hizbStaticData = [
  {'hizb': 1, 'juz': 1, 'startPage': 1},
  {'hizb': 2, 'juz': 1, 'startPage': 12},
  // ... 58 more
];

/// List of 240 Rub' entries, index 0 = Rub' 1
const List<Map<String, dynamic>> rubStaticData = [
  {'rub': 1, 'hizb': 1, 'startPage': 1},
  {'rub': 2, 'hizb': 1, 'startPage': 4},
  // ... 238 more
];
```

**Invariants**:
- `juzStaticData.length == 30`
- `hizbStaticData.length == 60`
- `rubStaticData.length == 240`
- All `startPage` values ∈ [1, 604]
- Each Juz i covers Hizbs `(i-1)*2+1` and `(i-1)*2+2`
- Each Hizb h covers Rub' `(h-1)*4+1` through `(h-1)*4+4`

---

## Contract 3: QuranScreen → quran_pages.dart (Page Tab Data)

**Direction**: `QuranScreen` reads from `lib/data/quran_pages.dart`

```dart
// Existing: const Map<int, List<Map<String, int>>> quranPageBoundaries
// Used as:
final primarySurahId = quranPageBoundaries[pageNumber]!.first['surah']!;
final surahNameAr = surahStaticData.firstWhere((s) => s['id'] == primarySurahId)['nameAr'];
```

**Precondition**: `pageNumber ∈ [1, 604]` (all keys guaranteed present in `quranPageBoundaries`)
**No mutation**: read-only access

---

## Contract 4: TabBar Visual Contract

**Tab order** (fixed, left-to-right in LTR; right-to-left in RTL):
| Index | AR label | EN label |
|-------|----------|----------|
| 0 | السور | Surahs |
| 1 | الصفحات | Pages |
| 2 | الأجزاء | Juz |

**Default active tab**: Index 0 (Surah)
**Tab switching**: Tap only — `NeverScrollableScrollPhysics` on `TabBarView`
**Tab indicator**: App primary color (`AppConstants.primaryGreen`)

---

## Contract 5: Juz Tab Expand/Collapse UX Contract

**Tree structure**:
```
Juz 1 (collapsed by default)
  └── Hizb 1 (collapsed)
       ├── Rub' 1: الربع الأول  → SurahScreen(pageNumber: rubStartPage)
       ├── Rub' 2: النصف        → SurahScreen(pageNumber: rubStartPage)
       ├── Rub' 3: الربع الثالث → SurahScreen(pageNumber: rubStartPage)
       └── Rub' 4: الربع الأخير → SurahScreen(pageNumber: rubStartPage)
  └── Hizb 2 (collapsed)
       ├── Rub' 5 ... Rub' 8
...
Juz 30
  └── Hizb 59, Hizb 60
```

**Tap semantics**:
- Tap Juz row → expand/collapse (does NOT navigate)
- Tap Hizb row → expand/collapse (does NOT navigate)
- Tap Rub' row → navigate to `SurahScreen(pageNumber: rub.startPage)`
- Tapping the Juz label (not arrow) → expand/collapse (same as arrow)

**State**: Expand state is in-memory only; resets when Juz tab is rebuilt (no persistence).
