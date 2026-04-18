# AnalyticsService API Documentation

## Overview

`AnalyticsService` provides local tracking for user events without using Firebase. It uses `StorageService` to persist analytics data locally on the device.

## Architecture

- **Pattern**: Singleton pattern for consistent access
- **Storage**: Uses `StorageService` to persist analytics data
- **Privacy**: All data stored locally, no external transmission
- **Location**: `lib/services/analytics_service.dart`

## Key Methods

### `logOnboardingComplete()`

Log when onboarding is completed.

**Returns**: `void`

**Example**:
```dart
final service = AnalyticsService();
service.logOnboardingComplete();
```

**Note**: This is a convenience method. The actual flag is set by `StorageService.setOnboardingComplete()`.

---

### `logAppsSaved(int appCount)`

Log when apps are saved after selection.

**Parameters**:
- `appCount` (int): Number of apps saved

**Returns**: `void`

**Example**:
```dart
final service = AnalyticsService();
service.logAppsSaved(5);
```

**Note**: Blocked apps are saved via `StorageService.saveBlockedApps()`.

---

### `logUserAction({required String action, required String contentId})`

Log user action on intervention overlay (close app vs continue).

**Parameters**:
- `action` (String): Action taken - 'close_app' or 'continue'
- `contentId` (String): ID of the content shown

**Returns**: `void`

**Example**:
```dart
final service = AnalyticsService();
service.logUserAction(
  action: 'close_app',
  contentId: 'quran_1:1',
);
```

**Note**: Statistics are handled by `intervention_overlay_screen` calling `UserStatistics.recordInterruption()`.

---

### `logServiceHealthSnapshot(Map<String, dynamic> metrics)`

Log a snapshot of native service-health metrics.

**Parameters**:
- `metrics` (Map<String, dynamic>): Service health metrics

**Returns**: `void`

**Example**:
```dart
final service = AnalyticsService();
service.logServiceHealthSnapshot({
  'status': 'healthy',
  'uptime': 3600,
  'monitoring_active': true,
});
```

---

### `getReadingProgress()`

Get reading progress summary.

**Returns**: `Map<String, int>` - Progress metrics including:
- `ayahs_read` (int): Total ayahs read
- `thikr_read` (int): Total thikr read
- `supplications` (int): Total supplications read
- `total_content` (int): Total unique content items viewed
- `times_closed_app` (int): Times user closed the app
- `times_continued` (int): Times user continued reading

**Example**:
```dart
final service = AnalyticsService();
final progress = service.getReadingProgress();
print('Ayahs read: ${progress['ayahs_read']}');
print('Times closed app: ${progress['times_closed_app']}');
```

---

### Getters

#### `timesClosedApp`

Get quick stat: how many times user chose to close app.

**Returns**: `int`

**Example**:
```dart
final service = AnalyticsService();
final closedCount = service.timesClosedApp;
```

---

#### `timesContinued`

Get quick stat: how many times user chose to continue.

**Returns**: `int`

**Example**:
```dart
final service = AnalyticsService();
final continuedCount = service.timesContinued;
```

---

#### `ayahsRead`

Get quick stat: total ayahs read.

**Returns**: `int`

**Example**:
```dart
final service = AnalyticsService();
final ayahs = service.ayahsRead;
```

---

#### `thikrRead`

Get quick stat: total thikr read.

**Returns**: `int`

**Example**:
```dart
final service = AnalyticsService();
final thikr = service.thikrRead;
```

---

## Data Tracking

### Content IDs Format

- **Quran**: `quran_{surah}:{ayah}` (e.g., `quran_1:1`)
- **Supplications**: `supplication_{id}` (e.g., `supplication_1`)

### Reading Progress Calculation

The service calculates reading progress by:
1. Loading statistics from `StorageService`
2. Iterating through `contentViewed` map
3. Categorizing content by ID prefix:
   - `quran_` → counted as ayahs
   - `supplication_` → counted as supplications and thikr

## Privacy

- All analytics data is stored locally
- No data is transmitted externally
- Data is stored via `StorageService` using SharedPreferences
- Users can clear all data through app settings

## Thread Safety

The service uses singleton pattern and is thread-safe. All methods are synchronous and safe to call from any thread.

## Dependencies

- `StorageService` - For data persistence
- `UserStatistics` - For interruption tracking (via StorageService)

## Best Practices

1. **Use for local tracking only**: This service is for local analytics, not external tracking
2. **Don't block UI**: All methods are synchronous and fast
3. **Combine with UserStatistics**: For comprehensive user behavior tracking
