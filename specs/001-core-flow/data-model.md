# Data Model: Core Flows (001-core-flow)

**Branch**: `001-core-flow` | **Date**: 2025-02-14

## Overview

Unified Quran progress and content scheduling. Entities and storage keys are derived from the feature spec and existing codebase.

---

## Entities

### 1. QuranProgress (Logical – Stored as Keys)

| Field                | Type | Storage Key                          | Description                                                    |
| -------------------- | ---- | ------------------------------------ | -------------------------------------------------------------- |
| last_displayed_index | int  | `flutter.quran_last_displayed_index` | 0-based global index (0–6235) of last verse in displayed chunk |
| prefetch_index       | int  | `flutter.quran_content_index`        | 0-based index of next verse to display (overlay/notification)  |
| content_index        | int  | (alias)                              | Same as prefetch_index                                         |

**State transitions:**

- Display chunk → set `last_displayed_index` to last verse in chunk
- After display → set `prefetch_index` = `last_displayed_index + 1` (wrap at 6236)

---

### 2. ContentItem (SharedPreferences JSON)

| Field           | Type    | Required    | Description                    |
| --------------- | ------- | ----------- | ------------------------------ |
| id              | string  | yes         | e.g. `quran_2_13`, `adhkar_42` |
| type            | string  | yes         | `quran` \| `supplication`      |
| category        | string  | yes         | Smart selection category       |
| arabic          | string? | no          | Arabic text                    |
| transliteration | string? | no          | Transliteration                |
| reference       | string  | yes         | e.g. "Al-Baqarah 13-15"        |
| ayahUQnumber    | int?    | yes (Quran) | DB row id                      |
| page            | int?    | yes (Quran) | Quran page number              |
| endAyahNum      | int?    | no          | Last ayah in chunk             |
| categoryId      | int?    | no          | Adhkar category id             |

**Validation:**

- Quran: `id` format `quran_{surahId}_{ayahNum}`; `surahId` 1–114; `ayahNum` ≥ 1
- Adhkar: `categoryId` for time-based visibility

---

### 3. ScheduledContent (SharedPreferences)

| Key                                  | Value Type  | Description                                  |
| ------------------------------------ | ----------- | -------------------------------------------- |
| `flutter.scheduled_content`          | JSON object | Next content to display (ContentItem schema) |
| `flutter.recently_shown_content_ids` | JSON array  | Recently shown IDs for anti-repetition       |

---

### 4. AppSettings (SharedPreferences)

| Field                         | Storage          | Description                           |
| ----------------------------- | ---------------- | ------------------------------------- |
| content_enabled_quran         | bool             | Enable/disable Quran in mix           |
| content_enabled_adhkar        | bool             | Enable/disable Adhkar                 |
| interruption_interval_minutes | int              | Minutes between intervention overlays |
| blocked_apps                  | List<BlockedApp> | Package names to monitor              |
| notification_interval         | int              | iOS notification interval (minutes)   |
| onboarding_complete           | bool             | Onboarding done                       |

---

### 5. Chunk (Logical – DB-backed)

A chunk is a multi-verse segment from the Quran DB. Identified by:

- `surah_num` (1–114)
- Start `ayah_num`
- `chunks` column in DB (groups verses)

**Chunk boundaries** come from the Quran database `chunks` column. Progress is saved as the **start** of the current chunk containing the verse.

---

## Relationships

```
QuranProgress (last_displayed_index)
    → Maps to verse (surah, ayah) via DB id
    → Verse belongs to Chunk (DB chunks column)

ContentItem (Quran)
    → ayahUQnumber → DB row
    → endAyahNum → last verse in chunk

ContentScheduler
    → Reads prefetch_index
    → Writes scheduled_content
    → Advances prefetch after display

Overlay / Notification
    → Reads scheduled_content
    → On display: writes last_displayed_index, prefetch_index
```

---

## Storage Keys (SharedPreferences – Native Bridge)

| Key                                  | Type | Written By                         | Read By                |
| ------------------------------------ | ---- | ---------------------------------- | ---------------------- |
| `flutter.quran_last_displayed_index` | int  | Flutter (reader), Native (overlay) | Flutter (home), Native |
| `flutter.quran_content_index`        | int  | Flutter, Native                    | Flutter, Native        |
| `flutter.scheduled_content`          | JSON | Flutter ContentScheduler           | Native ContentManager  |
| `flutter.blocked_apps`               | JSON | Flutter                            | Native Monitor         |
| `flutter.app_settings`               | JSON | Flutter                            | Native services        |

---

## State Transitions

1. **Reader exit** → Flutter sets `last_displayed_index`, `prefetch_index` from current page/verse
2. **Overlay displays chunk** → Native sets `last_displayed_index` (last ayah), `prefetch_index` (next)
3. **Notification displays** → Same as overlay
4. **Home loads** → Reads `last_displayed_index`, fetches chunk, shows "Continue Reading"
5. **ContentScheduler** → Reads `prefetch_index`, fetches chunk, writes `scheduled_content`, advances prefetch (or defers to native on overlay shown)
