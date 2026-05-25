# Research: Fix iOS Choose-Apps and Content Notification Behavior

**Branch**: `003-ios-apps-notification-fix` | **Date**: 2025-02-16

## Decision 1: Trigger "Content Notification When User Opens Blocked App" on iOS

**Decision**: Use DeviceActivityMonitor (DeviceActivityEvent) to detect when the user starts using an app from the blocked list. When a matching app-usage event occurs, schedule and deliver a content notification. Blocked app tokens/bundle IDs must be shared with the extension via App Group.

**Rationale**: iOS does not provide foreground-app detection like Android UsageStats. FamilyControls/ManagedSettings apply shields when user opens blocked apps but do not expose an "app opened" callback before the shield. DeviceActivityMonitor can observe app usage events and trigger logic. A DeviceActivityMonitor extension runs in the background when the system invokes it based on configured schedules.

**Implementation detail (T007–T008)**: Extension reads blocked bundle IDs from App Group. When blocked app usage is detected, it schedules a content notification via `UNUserNotificationCenter` (extension runs in a separate process; cannot use Runner's NotificationManager).

**Alternatives considered**:
- Shield Action only: User taps "I have read" on shield—already exists; does not send content notification on "open blocked app"
- BGTaskScheduler: Best-effort, system may not run; does not detect "user opened app X"
- Polling from main app: Requires app to be in foreground or background—defeats scenario when app is killed

---

## Decision 2: Content Notifications When App Is Backgrounded or Terminated

**Decision**: Schedule content notifications from native (Swift) when the app launches or becomes active, using a future trigger (UNCalendarNotificationTrigger or UNTimeIntervalNotificationTrigger with delay). The notification request is registered with the system, so it will fire even when the app is killed. Continue scheduling from Flutter on lifecycle pause as today.

**Rationale**: Currently scheduling only happens on Flutter lifecycle pause. If the app is force-killed before that, the schedule never runs. By pre-scheduling from native on app launch, we ensure at least one notification is queued with the system.

**Alternatives considered**:
- BGAppRefreshTask: Best-effort; system may delay or skip
- Rely only on Flutter pause: Fails when app is killed before pause; current bug

**Implementation detail (T013)**: On `applicationDidBecomeActive`, StorageService writes latest content/interval to App Group so next cold start has current data. No method channel—Flutter writes on resume.

---

## Decision 3: Choose-Apps Persistence and Mapping on iOS

**Decision**: Blocked apps are stored as FamilyActivitySelection tokens in ScreenTimeService (App Group). Bundle IDs are derived from tokens for Flutter/native sync. Ensure the mapping between Flutter's blocked_apps_list (bundle IDs) and ScreenTime tokens is correct, and that applyShields receives the right bundle IDs.

**Rationale**: User reported "choose apps logic isn't working"—likely a persistence or applyShields mapping issue. Validation and logging should be improved.
