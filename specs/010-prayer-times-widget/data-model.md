# Data Model: Prayer Times Home Screen Widget

**Date**: 2026-02-26 | **Branch**: `010-prayer-times-widget`

## Entities

### WidgetPrayerData

The data payload the widget reads from native storage to render its UI. Written by Flutter after prayer time calculation, read by native widget code.

| Field | Type | Description | Source |
|-------|------|-------------|--------|
| `fajr` | Int64 (ms) | Today's Fajr time as Unix timestamp in milliseconds | `PrayerService.syncPrayerTimesToNative()` |
| `dhuhr` | Int64 (ms) | Today's Dhuhr time | Same |
| `asr` | Int64 (ms) | Today's Asr time | Same |
| `maghrib` | Int64 (ms) | Today's Maghrib time | Same |
| `isha` | Int64 (ms) | Today's Isha time | Same |
| `language` | String | `"ar"` or `"en"` | `AppSettings.language` via StorageService |
| `prayerEnabled` | Bool | Whether prayer feature is enabled | `PrayerTimeSettings.enabled` |

### Derived at Render Time (not stored)

These values are computed by the native widget code at render time, not stored:

| Field | Type | Description | Computation |
|-------|------|-------------|-------------|
| `nextPrayer` | Enum | Which prayer is next | Compare current time against stored timestamps |
| `countdown` | String | "Xh Ym" remaining | Diff between next prayer timestamp and `now` |
| `hijriDate` | String | Current Hijri date | Android: `HijrahDate.now()`, iOS: `Calendar(.islamicUmmAlQura)` |
| `isConfigured` | Bool | Whether to show times or setup prompt | `prayerEnabled && fajr > 0` |

## Storage Keys

### Android — SharedPreferences (`FlutterSharedPreferences`)

Existing keys reused (already written by Flutter):

| Key | Type | Description |
|-----|------|-------------|
| `flutter.prayer_time_today_fajr` | Int | Today's Fajr timestamp (ms) |
| `flutter.prayer_time_today_dhuhr` | Int | Today's Dhuhr timestamp (ms) |
| `flutter.prayer_time_today_asr` | Int | Today's Asr timestamp (ms) |
| `flutter.prayer_time_today_maghrib` | Int | Today's Maghrib timestamp (ms) |
| `flutter.prayer_time_today_isha` | Int | Today's Isha timestamp (ms) |
| `flutter.app_language` | String | `"ar"` or `"en"` |

New key needed:

| Key | Type | Description |
|-----|------|-------------|
| `flutter.prayer_enabled` | Bool | Whether prayer feature is enabled (for widget unconfigured state) |

### iOS — App Group UserDefaults (`group.com.ahmed.hisn`)

New keys (written via AppGroupManager, read by WidgetKit extension):

| Key | Type | Description |
|-----|------|-------------|
| `widget_prayer_fajr` | Int64 | Today's Fajr timestamp (ms) |
| `widget_prayer_dhuhr` | Int64 | Today's Dhuhr timestamp (ms) |
| `widget_prayer_asr` | Int64 | Today's Asr timestamp (ms) |
| `widget_prayer_maghrib` | Int64 | Today's Maghrib timestamp (ms) |
| `widget_prayer_isha` | Int64 | Today's Isha timestamp (ms) |
| `widget_prayer_language` | String | `"ar"` or `"en"` |
| `widget_prayer_enabled` | Bool | Whether prayer feature is enabled |

## State Transitions

```
Widget States:
  UNCONFIGURED ──[user enables prayer + sets location]──> CONFIGURED
  CONFIGURED ──[user disables prayer feature]──> UNCONFIGURED
  CONFIGURED ──[midnight / settings change]──> CONFIGURED (refreshed data)
  CONFIGURED ──[each prayer passes]──> CONFIGURED (next prayer highlighted)
```

## Validation Rules

- All five prayer timestamps must be > 0 for the widget to be in CONFIGURED state.
- `prayerEnabled` must be `true` for the widget to display times.
- If any timestamp is 0 or `prayerEnabled` is false, show UNCONFIGURED prompt.
- Countdown must never show negative values; if next prayer is in the past and all have passed, show "—" or wrap to next day's Fajr.
- Language must be one of `"ar"` or `"en"`; default to `"ar"` if missing.
