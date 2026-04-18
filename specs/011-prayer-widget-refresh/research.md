# Research: Prayer Widget Refresh Button

**Branch**: 011-prayer-widget-refresh  
**Date**: 2026-03-04

## 1. Location source on refresh

**Decision**: Use existing `PrayerServiceHelper.getCurrentLocation()` (method channel) when available; fallback to Dart `LocationService().determinePosition()` if native returns null or is unavailable. Persist result via `StorageService.savePrayerSettings(settings)` with updated latitude/longitude so subsequent `PrayerService.getTodayPrayerTimes()` uses the new location.

**Rationale**: Prayer flow already uses `PrayerServiceHelper` for native integration and `StorageService.loadPrayerSettings()` for calculation. Reusing the same path keeps one source of truth and avoids duplicate location logic. If native `getCurrentLocation` is not implemented on a platform, `LocationService` (geolocator) provides a Dart fallback.

**Alternatives considered**: (A) Only `LocationService` — would bypass native permission UX. (B) Only native — would leave no fallback on platforms where method is missing. Chosen approach allows both.

---

## 2. Failure feedback (toast/snackbar)

**Decision**: Use Flutter `ScaffoldMessenger.of(context).showSnackBar(SnackBar(...))` with `SnackBarBehavior.floating` and localized message text. Match existing app usage (e.g. `lib/screens/settings_screen.dart`, `lib/utils/themes.dart`).

**Rationale**: Spec requires toast/snackbar; the app already uses floating SnackBars and theme from `themes.dart`. No new dependency or pattern.

**Alternatives considered**: Inline widget message (spec chose toast). Dialog would block UI; spec says "without blocking."

---

## 3. Refresh control placement (header icon)

**Decision**: Add a refresh icon button in the prayer widget header row, beside the existing time icon (`Icons.access_time_rounded`). Use `Icons.refresh_rounded` or `Icons.sync_rounded`. Header is the `Row` with title "أوقات الصلاة" / "PRAYER TIMES" in `PrayerTimesWidget.build()`.

**Rationale**: Spec requires "icon in widget header or title area." Current header has `MainAxisAlignment.spaceBetween` with title and one icon; adding a second icon (refresh) there is minimal layout change and keeps the control visible and scannable.

**Alternatives considered**: Separate row for refresh (adds height). Bottom corner (spec preferred header). Labeled button (spec chose icon-only).

---

## 4. Localization of messages

**Decision**: Add new l10n keys in `app_en.arb` and `app_ar.arb` for refresh failure messages (e.g. "Could not get location", "Location unavailable", "Prayer times could not be updated"). Use `AppLocalizations.of(context)` in the widget to show the SnackBar text. No new localization framework.

**Rationale**: Spec requires full localization of user-facing messages. App already uses `.arb` + generated `AppLocalizations`; adding keys and using them keeps consistency.

**Alternatives considered**: Hardcoded strings (rejected per spec). Single language (rejected per spec).

---

## 5. Debounce / single refresh in flight

**Decision**: Guard the refresh handler with a boolean `_isRefreshing` (or similar). While true, ignore further taps and show loading state on the icon (e.g. `CircularProgressIndicator` small, or disabled icon). Set false when `_loadData()` (or dedicated refresh method) completes.

**Rationale**: Spec requires "at most one refresh runs at a time" and "control indicates update in progress." A single in-flight flag is sufficient; no timer or queue needed.

**Alternatives considered**: Timer-based debounce (adds delay; spec says "until current refresh completes"). Queue of requests (unnecessary for one-at-a-time).
