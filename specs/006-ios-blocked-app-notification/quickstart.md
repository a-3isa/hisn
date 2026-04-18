# Quickstart: iOS Blocked App Content Notifications

**Branch**: `006-ios-blocked-app-notification` | **Date**: 2026-02-16

## Prerequisites

- Xcode, iOS 15+ device or simulator (Family Controls requires real device for full testing)
- Flutter 3.x
- Family Controls authorization granted for the app

## Implementation Order

1. **Remove Shield extensions** from Xcode project
   - Edit `ios/Runner.xcodeproj/project.pbxproj`: remove ShieldConfiguration and ShieldAction targets, embed entries, dependencies
   - Optionally delete `ios/ShieldConfiguration/` and `ios/ShieldAction/` (or exclude from build)

2. **Disable shielding in applyShields**
   - In `ScreenTimeManager.applyShields`: do not set `store.shield.applications`; persist selection and write bundle IDs to App Group only
   - Ensure DeviceActivity schedule (if used) still receives the selection for monitoring

3. **Extend App Group payload**
   - Add `show_during_usage` to `AppGroupManager.writeContentNotification` (or new method)
   - Flutter: pass `showOverlayDuringUsage` when calling `writeContentNotificationToAppGroup`

4. **Enhance DeviceActivityMonitor**
   - On `eventDidReachThreshold`: schedule immediate notification (1–5 s); if show_during_usage and interval > 0, schedule `hesn_blocked_app_during_usage` for interval minutes later
   - Ensure notification content is read from App Group (title, body, userInfo)

5. **Main app: cancel on resume**
   - In AppDelegate `applicationDidBecomeActive` (or equivalent), cancel pending notification with identifier `hesn_blocked_app_during_usage`

6. **Update strip scripts** (if kept)
   - `strip_shield_extensions_for_app_store.rb` and `strip_shield_extensions_for_no_fc.rb` reference Shield extensions that no longer exist; remove or update to no-op

## Key Files

| File | Changes |
|------|---------|
| `ios/Runner.xcodeproj/project.pbxproj` | Remove Shield targets and refs |
| `ios/Runner/ScreenTimeManager.swift` | applyShields: don't set shield.applications |
| `ios/Runner/AppGroupManager.swift` | Add show_during_usage key |
| `ios/Runner/AppDelegate.swift` | writeContentNotification handler: accept showDuringUsage; on resume: cancel during-usage notification |
| `ios/DeviceActivityMonitor/DeviceActivityMonitorExtension.swift` | Schedule immediate + delayed notification; read show_during_usage |
| `lib/main.dart` | writeContentNotificationToAppGroup: pass showOverlayDuringUsage |

## Verification

- Add app to blocked list, enable content notifications, open blocked app → notification within 5 s
- With show during usage on, stay in blocked app for interval → second notification
- Leave blocked app, return → timer resets (no stale during-usage notification)
- No overlay appears when opening blocked app
