# Research: iOS Blocked App Content Notifications

**Branch**: `006-ios-blocked-app-notification` | **Date**: 2026-02-16

## Decision 1: Remove Shield vs. Disable

**Decision**: Remove ShieldConfiguration and ShieldAction from the iOS build entirely (delete targets, references, embed entries from project.pbxproj).

**Rationale**: Spec clarification: "Remove from build." Reduces bundle size, avoids App Store validation issues with Shield extension identifiers, and eliminates dead code. The strip scripts (`strip_shield_extensions_for_app_store.rb`, `strip_shield_extensions_for_no_fc.rb`) currently modify pbxproj at build time; for this feature we permanently remove the extensions from the project.

**Alternatives considered**:
- Keep but disable: Adds maintenance burden and potential App Store risk.
- Build-time strip only: Same result but requires running a script; permanent removal is cleaner.

---

## Decision 2: Monitoring Without Blocking

**Decision**: Do not set `store.shield.applications` when applying "blocked" apps. Persist the selection (FamilyActivitySelection tokens) and write bundle IDs to App Group for DeviceActivityMonitor. User opens monitored apps freely; no shield is shown. DeviceActivityMonitor receives `eventDidReachThreshold` when the user uses a monitored app (usage tracking is independent of blocking).

**Rationale**: Spec requires "no overlay"—user must open the blocked app normally. ManagedSettings shielding causes a system default shield to appear when blocked. Disabling shielding allows the app to open; DeviceActivity framework tracks usage separately and fires events based on DeviceActivitySchedule/Event configuration.

**Alternatives considered**:
- Keep blocking with no custom shield: System would still show a minimal shield; violates spec.
- Use a different detection mechanism: No simpler iOS API for app-usage detection in background.

**Implementation note**: Verify where DeviceActivityCenter.startMonitoring is invoked (if at all) and ensure the DeviceActivity schedule uses the selected app tokens for monitoring. The schedule may need to be started when applyShields is called, using the tokens for the activity context rather than for blocking.

---

## Decision 3: "During Usage" Interval and Timer Reset

**Decision**: (1) Use content notification interval (30/60/120 min) for during-usage notifications, not interruption interval. (2) On `eventDidReachThreshold`, schedule immediate notification (1–5 s) and, if show during usage is on, schedule a second notification for `intervalMinutes` later via `UNTimeIntervalNotificationTrigger`. (3) For timer reset when user leaves and returns: main app on `applicationDidBecomeActive` cancels any pending "during usage" notification (identifier `hesn_blocked_app_during_usage`). Next `eventDidReachThreshold` (when user returns to blocked app) schedules a fresh pair. This approximates reset since the extension cannot detect "user left app."

**Rationale**: DeviceActivityMonitor runs in a separate process and has no "intervalDidEnd" or "user left app" callback. The main app receives `applicationDidBecomeActive` when the user brings it to foreground—implying they left the blocked app. Cancelling the pending during-usage notification ensures we don't fire a stale one; the next entry to the blocked app triggers a new pair of notifications.

**Alternatives considered**:
- Rely only on extension: Cannot cancel or reset from extension.
- Use BGAppRefreshTask: Best-effort; does not reliably detect "left blocked app."

---

## Decision 4: Notification Delay (≤5 seconds)

**Decision**: Use 1–2 seconds delay for the "on open" content notification (current implementation uses 1 s). Meets the ≤5 s requirement.

**Rationale**: Existing DeviceActivityMonitor uses 1 s; sufficient for perceived responsiveness. No change needed unless testing shows delays.

---

## Decision 5: App Group Payload Additions

**Decision**: Add `show_during_usage` (Bool) and ensure `content_notification_interval_minutes` and `content_notification_last_dismiss_time` are written. Flutter already writes content/interval via `writeContentNotificationToAppGroup`; extend the payload to include `show_during_usage` from `AppSettings.showOverlayDuringUsage`.

**Rationale**: DeviceActivityMonitor must read these to decide whether to schedule the delayed during-usage notification. App Group is the only communication channel between the main app and the extension.
