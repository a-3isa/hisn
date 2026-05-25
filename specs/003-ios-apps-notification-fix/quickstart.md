# Quickstart: Fix iOS Choose-Apps and Content Notification Behavior

**Branch**: `003-ios-apps-notification-fix` | **Date**: 2025-02-16

## Prerequisites

- Xcode 15+, iOS 15+ device or simulator (FamilyControls limited on simulator)
- Flutter SDK 3.10+
- TestFlight build capability for validation

## Setup

```bash
cd hisn
flutter pub get
flutter run -d ios
# Or: Open ios/Runner.xcworkspace in Xcode, run on device
```

## Validation Flows

### 1. Choose-Apps: Blocked App → Content Notification (US1)

1. Open Settings, add apps to the blocked list (FamilyControls picker)
2. Apply shields / save
3. **Open one of the blocked apps** (from home screen or app switcher)
4. **Expected**: A content notification (Quran/Adhkar) appears
5. Remove an app from the list, save, open that app again
6. **Expected**: No content notification for that app
7. Background or close the app, reopen; verify selection persists

### 2. Content Notifications When Backgrounded (US2)

1. Enable content notifications in settings (interval > 0)
2. **Background the app** (home button or swipe up)
3. Wait for the configured interval
4. **Expected**: Content notification appears **without** opening the app
5. Force-close the app, wait for the interval
6. **Expected**: Content notification still appears on schedule
7. Repeat on **TestFlight** build—no regression

### 3. Choose-Apps Persistence

1. Add/remove apps from blocked list
2. Force-close the app, reopen
3. **Expected**: Selection is preserved; applyShields still reflects the list

## Key Paths

| Purpose | Path |
|---------|------|
| Spec | `specs/003-ios-apps-notification-fix/spec.md` |
| Plan | `specs/003-ios-apps-notification-fix/plan.md` |
| Content notification scheduling (Flutter) | `lib/main.dart` → `_scheduleContentNotificationIfEligible` |
| Content notification scheduling (iOS) | `ios/Runner/NotificationManager.swift`, `AppDelegate.swift` |
| Choose-apps / Screen Time | `ios/Runner/ScreenTimeManager.swift`, `ScreenTimeService.swift` |
| Shield extension | `ios/ShieldAction/ShieldActionExtension.swift` |
| Device activity (blocked-app trigger) | `ios/DeviceActivityMonitor/DeviceActivityMonitorExtension.swift` |

## Implementation Notes (003)

- **US2 (content when backgrounded/killed)**: Native pre-scheduling runs in `AppDelegate` on launch; Flutter writes content/interval to App Group on resume and when scheduling. Test by force-closing the app and waiting for the interval.
- **US1 (blocked app → notification)**: DeviceActivityMonitor extension is added; it receives `eventDidReachThreshold` when the user uses a blocked app. The **main app** must call `DeviceActivityCenter().startMonitoring(schedule, events:)` when blocked apps are set (e.g. in `ScreenTimeManager` after `applyShields`) so the system invokes the extension. If you do not add this call, the extension will not fire.
- **iOS 15+**: Validate on a device running iOS 15+ (FR-005). FamilyControls/DeviceActivity require a real device.
