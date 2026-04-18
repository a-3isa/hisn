# PrayerService API Documentation

## Overview

`PrayerService` manages prayer times calculation and prayer tracking for the Hesn app. It calculates accurate prayer times based on user's location and preferences, and tracks prayer completion for statistics.

## Architecture

- **Pattern**: Singleton pattern ensures consistent prayer time calculations
- **Dependencies**: Uses `adhan` package for accurate calculations
- **Storage**: Syncs prayer times to native code for adhan notifications, tracks completion in SharedPreferences
- **Location**: `lib/services/prayer_service.dart`

## Key Methods

### `getTodayPrayerTimes()`

Get today's prayer times based on user settings.

**Returns**: `Future<PrayerTimes?>` - Prayer times for today, or `null` if prayer tracking is disabled

**Example**:
```dart
final service = PrayerService();
final prayerTimes = await service.getTodayPrayerTimes();
if (prayerTimes != null) {
  print('Fajr: ${prayerTimes.fajr}');
  print('Dhuhr: ${prayerTimes.dhuhr}');
}
```

**Error Handling**: Returns `null` if calculation fails or tracking is disabled

---

### `getPrayerTimesForDate(DateTime date)`

Get prayer times for a specific date.

**Parameters**:
- `date` (DateTime): The date to calculate prayer times for

**Returns**: `Future<PrayerTimes?>` - Prayer times for the specified date, or `null` if tracking is disabled

**Example**:
```dart
final service = PrayerService();
final tomorrow = DateTime.now().add(Duration(days: 1));
final prayerTimes = await service.getPrayerTimesForDate(tomorrow);
```

---

### `getNextPrayer()`

Get the next upcoming prayer time.

**Returns**: `Future<Map<String, dynamic>?>` - Map containing:
- `name` (PrayerName): Name of the next prayer
- `time` (DateTime): Time of the next prayer
- `remaining` (Duration): Time remaining until the next prayer

**Example**:
```dart
final service = PrayerService();
final nextPrayer = await service.getNextPrayer();
if (nextPrayer != null) {
  print('Next prayer: ${nextPrayer['name']}');
  print('Time: ${nextPrayer['time']}');
}
```

---

### `markPrayerCompleted(PrayerName prayerName, {DateTime? prayerTime})`

Mark a prayer as completed for today.

**Parameters**:
- `prayerName` (PrayerName): The prayer to mark as completed
- `prayerTime` (DateTime?, optional): The time the prayer was performed (defaults to now)

**Returns**: `Future<void>`

**Example**:
```dart
final service = PrayerService();
await service.markPrayerCompleted(PrayerName.fajr);
```

---

### `isPrayerCompletedToday(PrayerName prayerName)`

Check if a specific prayer is completed today.

**Parameters**:
- `prayerName` (PrayerName): The prayer to check

**Returns**: `Future<bool>` - `true` if completed, `false` otherwise

**Example**:
```dart
final service = PrayerService();
final isCompleted = await service.isPrayerCompletedToday(PrayerName.dhuhr);
```

---

### `getTodayPrayerStatus()`

Get completion status for all five daily prayers.

**Returns**: `Future<Map<PrayerName, bool>>` - Map of prayer names to completion status

**Example**:
```dart
final service = PrayerService();
final status = await service.getTodayPrayerStatus();
print('Fajr completed: ${status[PrayerName.fajr]}');
```

---

### `getPrayerStatistics({DateTime? startDate, DateTime? endDate})`

Get prayer statistics for a date range.

**Parameters**:
- `startDate` (DateTime?, optional): Start of date range
- `endDate` (DateTime?, optional): End of date range

**Returns**: `Future<Map<String, dynamic>>` - Statistics including:
- `total` (int): Total prayer records
- `completed` (int): Number of completed prayers
- `completionRate` (int): Completion percentage (0-100)
- `byPrayer` (Map<PrayerName, int>): Count by prayer name

**Example**:
```dart
final service = PrayerService();
final stats = await service.getPrayerStatistics();
print('Completion rate: ${stats['completionRate']}%');
```

---

### `syncPrayerTimesToNative()`

Sync prayer times to native SharedPreferences for adhan notifications.

**Returns**: `Future<void>`

**Example**:
```dart
final service = PrayerService();
await service.syncPrayerTimesToNative();
```

**Note**: This method is typically called when prayer settings change or app starts.

---

## Calculation Methods

The service supports multiple calculation methods:
- `egyptian` - Egyptian General Authority of Survey (default)
- `north_america` - Islamic Society of North America
- `muslim_world_league` - Muslim World League
- `karachi` - University of Islamic Sciences, Karachi
- `dubai` - Dubai
- `kuwait` - Kuwait

## Madhab Support

- `shafi` - Shafi madhab (default)
- `hanafi` - Hanafi madhab

## Error Handling

All methods handle errors gracefully:
- Return `null` for failed calculations
- Log errors using `ErrorHandler.logError()` in debug mode
- Never throw exceptions that would crash the app

## Thread Safety

The service uses singleton pattern and is thread-safe. Multiple calls to the same method are safe.

## Dependencies

- `adhan` package for prayer time calculations
- `StorageService` for settings and prayer records
- Native platform channels for adhan scheduling
