# Data Model: Prayer Widget Refresh

**Branch**: 011-prayer-widget-refresh  
**Date**: 2026-03-04

## Scope

This feature does not introduce new persistent entities. It adds ephemeral UI state and reuses existing models.

## Existing entities (unchanged)

| Entity | Location | Purpose |
|--------|----------|---------|
| **PrayerTimeSettings** | `lib/models/prayer_time_settings.dart` | latitude, longitude, calculationMethod, madhab, enabled. Persisted via `StorageService.savePrayerSettings` / `loadPrayerSettings`. |
| **PrayerTimes** | adhan package | Fajr, Dhuhr, Asr, Maghrib, Isha (DateTime). Result of calculation from coordinates + params. |
| **PrayerRecord** | `lib/models/prayer_record.dart` | Completion status per prayer; used for UI checkmarks. |

## New / updated state (ephemeral only)

| State | Owner | Type | Lifecycle |
|-------|--------|------|-----------|
| **isRefreshing** | PrayerTimesWidget (or equivalent) | bool | True from tap until refresh completes (success or failure). Used to disable icon and show loading. |

## Validation rules (from spec)

- Refresh MUST use device current location when available and then update stored `PrayerTimeSettings` (latitude, longitude).
- When current location is unavailable, use last stored `PrayerTimeSettings` for recalculation only (do not overwrite stored location).
- At most one refresh operation in flight (enforced by isRefreshing guard).

## State transitions

- **Idle** → **Refreshing**: User taps refresh icon; isRefreshing = true.
- **Refreshing** → **Idle (success)**: Location obtained (or fallback used), settings saved if updated, prayer times recalculated, widget updated; isRefreshing = false.
- **Refreshing** → **Idle (failure)**: Location unavailable and no stored location, or calculation error; show SnackBar; isRefreshing = false.
