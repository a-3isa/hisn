# Research: Prayer Times Home Screen Widget

**Date**: 2026-02-26 | **Branch**: `010-prayer-times-widget`

## R1: Android Widget Framework — RemoteViews vs Jetpack Glance

**Decision**: RemoteViews (traditional AppWidget API)

**Rationale**: The project does not use Jetpack Compose anywhere. Introducing Glance would add a Compose runtime dependency (~3MB) for a single feature. RemoteViews is stable, well-documented, and sufficient for a static-data widget with periodic updates. The widget layout is simple (text list + highlight), which RemoteViews handles cleanly.

**Alternatives considered**:
- **Jetpack Glance**: Modern Compose-based widget API. Rejected because: adds Compose dependency to a non-Compose project; Glance is still relatively new with limited backward compatibility; the widget UI is simple enough that RemoteViews XML is adequate.
- **Flutter home_widget package**: Provides Flutter-native widget creation. Rejected because: it still requires native XML layouts under the hood for Android; adds an extra dependency layer; direct native implementation gives full control over update scheduling and is more maintainable for this project's architecture.

---

## R2: iOS Widget Data Bridge — UserDefaults vs App Group

**Decision**: Sync prayer times to App Group UserDefaults (`group.com.ahmed.hisn`)

**Rationale**: iOS WidgetKit extensions run in a separate process and cannot access the main app's UserDefaults.standard. The project already uses App Group `group.com.ahmed.hisn` for ShieldConfiguration and DeviceActivityMonitor data (via `AppGroupManager`). Prayer times must be written to App Group UserDefaults so the WidgetKit extension can read them.

**Current state**: Flutter writes prayer times to `UserDefaults.standard` via `shared_preferences`. iOS native code (`PrayerNotificationScheduler`) reads from standard UserDefaults with `flutter.` prefix fallback. WidgetKit cannot access this.

**Implementation**: Extend `AppGroupManager` to write/read prayer time data for the widget. Flutter triggers the sync via the existing `com.ahmed.app/prayer` method channel after `syncPrayerTimesToNative()`, adding a new `syncWidgetData` call that writes to App Group.

**Alternatives considered**:
- **Shared App Group container file (JSON)**: More complex; UserDefaults is simpler for key-value data of this size.
- **CoreData shared container**: Massive overkill for 5 timestamps + metadata.

---

## R3: Hijri Date on Native Side

**Decision**: Compute natively on each platform

**Rationale**: The widget must display the Hijri date without the Flutter engine running. Both platforms have Hijri calendar support:
- **Android**: `java.time.chrono.HijrahChronology` (available since API 26; project min is API 24, so include a simple fallback or use `HijrahDate` with API check)
- **iOS**: `Calendar(identifier: .islamicUmmAlQura)` — built into Foundation

This avoids the need for Flutter to pre-compute and sync the Hijri date string, which could become stale if the widget renders after midnight without a Flutter sync.

**Alternatives considered**:
- **Flutter pre-computes Hijri string and syncs to native storage**: Simpler but fragile — if the app isn't opened on a given day, the widget would show yesterday's Hijri date. Rejected.
- **Embed a third-party Hijri library on each platform**: Unnecessary — both platforms have built-in support.

---

## R4: Widget Update Strategy — Countdown Timer Refresh

**Decision**: Platform-standard periodic updates

**Android**:
- Use `android:updatePeriodMillis` in widget metadata for coarse updates (minimum 30 minutes per Android docs).
- For minute-level countdown updates, schedule an `AlarmManager.setRepeating()` alarm every 60 seconds that triggers `AppWidgetManager.notifyAppWidgetUpdate()`. Cancel when no widgets are active (query `AppWidgetManager.getAppWidgetIds()`).
- On prayer time transitions (each prayer passes), the alarm-triggered update naturally refreshes the highlight.

**iOS**:
- WidgetKit uses a Timeline with entries. Provide a timeline with one entry per minute from now until the next prayer, then a new entry at each prayer transition.
- Use `.atEnd` reload policy so WidgetKit requests a new timeline when the current one expires.
- Cap timeline entries at ~60 (1 hour of per-minute entries) to stay within WidgetKit memory limits, then reload.

**Battery impact**: Both approaches are standard platform patterns designed for battery efficiency. Android's AlarmManager respects Doze mode. iOS WidgetKit manages budgets automatically.

**Alternatives considered**:
- **WorkManager (Android)**: Minimum interval is 15 minutes; too coarse for per-minute countdown.
- **Background fetch (iOS)**: Not applicable; WidgetKit's built-in timeline is the correct mechanism.

---

## R5: Flutter-to-Widget Update Signal

**Decision**: Broadcast widget update from Flutter after prayer settings change

**Android**: After `PrayerService.syncPrayerTimesToNative()` completes, send an explicit broadcast intent (`ACTION_APPWIDGET_UPDATE`) to trigger immediate widget refresh. This covers FR-005 (settings changes reflected without re-adding widget).

**iOS**: After syncing prayer data to App Group, call `WidgetCenter.shared.reloadAllTimelines()` via the existing method channel. This forces WidgetKit to re-query the timeline provider immediately.

**Implementation**: Add a `refreshWidget()` method to `PrayerServiceHelper` that calls native via method channel after sync. Both platforms handle the native-side refresh.
