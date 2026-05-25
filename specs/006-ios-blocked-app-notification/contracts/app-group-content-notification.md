# Contract: App Group Content Notification Payload

**Branch**: `006-ios-blocked-app-notification` | **Date**: 2026-02-16

## Producer: Flutter (main app)

Writes via MethodChannel `com.ahmed.app/content_notification` → `writeContentNotificationToAppGroup` handler in AppDelegate, which calls `AppGroupManager.writeContentNotification(...)`.

**Payload** (extended for this feature):

| Key | Type | Required | Description |
|-----|------|----------|-------------|
| title | String | Yes | Notification title (e.g. "القرآن الكريم") |
| body | String | Yes | Notification body (verse/dhikr text) |
| intervalMinutes | Int | Yes | 30, 60, 120, or 0 (off) |
| lastDismissTime | Int | Yes | ms since epoch |
| showDuringUsage | Bool | **NEW** | If true, extension schedules during-usage notification |
| contentType | String | No | "quran" or "hisn" |
| surahId | Int | No | For Quran navigation |
| ayahNum | Int | No | For Quran navigation |
| ... | | | Other userInfo keys for navigation |

## Consumer: DeviceActivityMonitor extension

Reads from App Group UserDefaults. On `eventDidReachThreshold`:

1. Read `content_notification_*` keys
2. If `interval_minutes` > 0: schedule immediate notification (1–5 s)
3. If `show_during_usage` == true and `interval_minutes` > 0: schedule second notification for `interval_minutes` later, identifier `hesn_blocked_app_during_usage`

## MethodChannel: com.ahmed.app/content_notification

**Existing methods** (no signature change):

- `scheduleContentNotification` – Flutter → iOS; schedules content notification with delay
- `writeContentNotificationToAppGroup` – Flutter → iOS; writes payload to App Group

**Extension**: `writeContentNotificationToAppGroup` handler must accept and persist `showDuringUsage`.
