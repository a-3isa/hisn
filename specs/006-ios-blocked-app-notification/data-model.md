# Data Model: iOS Blocked App Content Notifications

**Branch**: `006-ios-blocked-app-notification` | **Date**: 2026-02-16

## Overview

This feature does not introduce new database entities. It extends the App Group payload and relies on existing Flutter/native storage. Data flows between Flutter (SharedPreferences), main app (App Group UserDefaults), and DeviceActivityMonitor extension (App Group UserDefaults).

## App Group Keys (UserDefaults, suite: group.com.ahmed.hisn)

| Key | Type | Purpose |
|-----|------|---------|
| `content_notification_title` | String | Title for content notification |
| `content_notification_body` | String | Body (verse/dhikr text) |
| `content_notification_userinfo` | Data (JSON) | Navigation args (contentType, surahId, ayahNum, etc.) |
| `content_notification_interval_minutes` | Int | 0=off, 30/60/120 |
| `content_notification_last_dismiss_time` | Int | ms since epoch |
| `show_during_usage` | Bool | **NEW** – if true, schedule during-usage notifications at interval |
| `blocked_apps_bundle_ids` | [String] | Blocked app bundle IDs (for reference; tokens in separate key) |

## Existing Entities (unchanged)

- **Blocked Apps List**: Stored as FamilyActivitySelection tokens in App Group (`blocked_apps_tokens`) and as bundle IDs for Flutter sync
- **AppSettings**: `contentNotificationIntervalMinutes`, `showOverlayDuringUsage` – Flutter persists; syncs to App Group when writing content notification

## State Transitions

- **On blocked app open** (eventDidReachThreshold): Extension reads App Group → schedules immediate notification (1–5 s) + optional delayed notification (interval minutes) if show_during_usage
- **On app resume**: Main app cancels pending `hesn_blocked_app_during_usage` notification (timer reset)
- **On content notification dismiss**: Flutter updates last dismiss time, clears content notification showing flag (existing behavior)
