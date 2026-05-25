# Phase 3: Fix Splash Screen Hang + Content Notification Stoppage

## Issue 1: Splash Screen Hang (Still Present)

### Root Cause

The previous fix (awaiting `Firebase.initializeApp`) was correct but **insufficient**. The real deadlock chain is:

1. [HesnMonitorService](file:///d:/hisn/android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt#25-1653) has `stopWithTask="false"` — when the user swipe-kills the app, **the process survives** because the service keeps it alive
2. `enginePreviouslyConfigured` (a companion object flag) is `true` from the previous Activity lifecycle
3. On re-launch, [main()](file:///d:/hisn/lib/main.dart#49-112) runs **in the same process**. `StorageService.init()` calls `SharedPreferences.getInstance()` — which can deadlock because [HesnMonitorService](file:///d:/hisn/android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt#25-1653) is actively writing to the same SharedPreferences file on its background `HandlerThread` via `commit()` (synchronous disk I/O)
4. The 3-second timeout in [main()](file:///d:/hisn/lib/main.dart#49-112) fires, but `StorageService.isInitialized` remains `false`
5. `HesnAppLoader._initializeBackgroundServices()` tries `StorageService.init()` again with a 4-second timeout — same deadlock
6. If the timeout fires again, the init chain proceeds but now [StorageService](file:///d:/hisn/lib/services/storage_service.dart#62-2118) is not initialized → all subsequent calls to [_ensureInitialized()](file:///d:/hisn/lib/services/storage_service.dart#240-246) throw `StateError`, which is caught and set as `_initError` 
7. `HesnAppLoader.build()` returns the **error screen** (`MaterialApp` with retry button) — but the user sees this as "stuck on splash" because the error screen may appear as a black/dark screen that looks like a hung splash

### Fix

#### [MODIFY] [main.dart](file:///d:/hisn/lib/main.dart)

1. **Wrap the entire [main()](file:///d:/hisn/lib/main.dart#49-112) pre-runApp section in a global timeout** (8 seconds max). If anything hangs, `runApp()` still gets called with a fallback state
2. **Remove the duplicate `StorageService.init()` from [main()](file:///d:/hisn/lib/main.dart#49-112)** — it's already called in [_initializeBackgroundServices()](file:///d:/hisn/lib/main.dart#139-261) with a 4s timeout. The double-init creates a race condition
3. **Add a global catch-all** so that no exception in [main()](file:///d:/hisn/lib/main.dart#49-112) can prevent `runApp()` from being called

---

## Issue 2: Content Notifications + Overlays Stop Working

### Root Cause

The content notification system has a **supply chain problem**:

1. `HesnMonitorService.showContentNotification()` calls `ContentManager.getContentWithMetadata()` which reads the `scheduled_content` key from SharedPreferences
2. Flutter writes this key via `ContentScheduler().scheduleNextContent()` — but only when the app is in the foreground (called in `addPostFrameCallback`)
3. After the service consumes all scheduled content, the `scheduled_content` key becomes empty/null
4. `ContentManager` falls back to native SQLite content, but if the DB hasn't been populated, it returns empty content
5. The `ContentProgressCoordinator` sends a refill request via broadcast → `MainActivity.refillRequestReceiver` → [invokeFlutterScheduleNext()](file:///d:/hisn/android/app/src/main/kotlin/com/ahmed/hisn/MainActivity.kt#103-118) → but **Flutter is not running** (Activity was destroyed), so the method channel call fails silently
6. Result: no more content notifications until the user manually opens the app, which triggers `ContentScheduler().scheduleNextContent()`

### Fix

#### [MODIFY] [HesnMonitorService.kt](file:///d:/hisn/android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt)

1. **When `ContentManager.getContentWithMetadata()` returns empty/null content**, the service should still show a notification using a **hardcoded fallback** (random Quran verse or dhikr from a small static pool) rather than silently failing
2. **After showing a content notification**, if the `scheduled_content` key is empty, **persist a flag** (`content_needs_flutter_refill`) so that on next app open, Flutter immediately refills

#### [MODIFY] [main.dart](file:///d:/hisn/lib/main.dart)

3. **In [_initializeBackgroundServices()](file:///d:/hisn/lib/main.dart#139-261)**, after `ContentScheduler().scheduleNextContent()`, check the `content_needs_flutter_refill` flag and schedule a second round if needed

## Proposed Changes Summary

| File | Change |
|------|--------|
| [main.dart](file:///d:/hisn/lib/main.dart) | Remove duplicate StorageService.init, add global timeout + catch-all around pre-runApp code |
| [HesnMonitorService.kt](file:///d:/hisn/android/app/src/main/kotlin/com/ahmed/hisn/HesnMonitorService.kt) | Add fallback content when scheduled_content is empty, set refill flag |

## Verification Plan

### Manual Testing

1. Install the app, set blocked apps, verify overlays work
2. Swipe-kill the app from recents
3. Wait for the content notification interval to pass → verify notification still appears
4. Tap the app icon → verify it opens without hanging on splash
5. Wait again → verify the next content notification fires
