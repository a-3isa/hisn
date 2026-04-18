# Data Model: Fix iOS Choose-Apps and Content Notification Behavior

**Branch**: `003-ios-apps-notification-fix` | **Date**: 2025-02-16

## Overview

No new entities. Reuses blocked apps list, content notification schedule, and ContentItem from 001-core-flow. Describes the data flow for iOS-specific fixes.

---

## Blocked Apps on iOS

| Storage | Key / Location | Format | Description |
|---------|----------------|--------|-------------|
| App Group | `blocked_apps_tokens` (ScreenTimeService) | Serialized FamilyActivitySelection | Opaque tokens for ManagedSettings shields |
| SharedPreferences | `flutter.blocked_apps_list` | JSON array of {packageName, appName, ...} | Flutter/native sync; on iOS, packageName = bundleId |

**Flow**:
1. User selects apps in FamilyControls picker → tokens + bundle IDs
2. ScreenTimeService saves tokens to App Group
3. Flutter saves bundle IDs to SharedPreferences
4. applyShields maps bundle IDs → tokens; applies shields
5. DeviceActivityMonitor (if used) needs blocked bundle IDs to detect "open blocked app"

---

## Content Notification Schedule (iOS)

| Field | Source | Description |
|-------|--------|-------------|
| intervalMinutes | AppSettings | Minutes between notifications |
| nextTriggerDate | Computed | Now + interval (or lastDismiss + interval) |
| content | StorageService.getNextScheduledContent() | Quran/Adhkar chunk for notification body |

**Scheduling**:
- Flutter: `_scheduleContentNotificationIfEligible()` on lifecycle pause
- Native (proposed): On app launch, compute next trigger and schedule UNNotificationRequest so it fires when app is killed
