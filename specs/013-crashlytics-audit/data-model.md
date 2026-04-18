# Data Model: Crashlytics Full-Coverage Audit & Fix

**Branch**: `013-crashlytics-audit` | **Date**: 2026-04-02

This feature does not introduce new persistent data entities. It improves the instrumentation layer that produces crash and diagnostic data sent to Firebase Crashlytics. The relevant entities are described below from the Crashlytics perspective.

## Entities Produced by This Feature

### CrashReport (fatal event)
Emitted by Crashlytics SDK when a fatal error is recorded.

| Field | Source | Notes |
|-------|--------|-------|
| `exception` | The caught error object | Maps from `recordFlutterFatalError` or `recordError(..., fatal: true)` |
| `stackTrace` | Dart/native stack trace | Symbolicated for iOS native frames after dSYM upload |
| `breadcrumbs` | `FirebaseCrashlytics.instance.log(...)` calls | Ordered log entries from session; populated by `ErrorHandler.logInfo/logEvent/logError` and new `ErrorHandler.logBreadcrumb` calls |
| `customKeys` | `FirebaseCrashlytics.instance.setCustomKey(...)` | **Currently empty — added by this feature.** Keys: `current_screen`, `last_api_operation`, `last_api_status`, `background_task`, `onboarding_step` |
| `sessionId` | SDK-managed | Auto |
| `platform` | SDK-managed | iOS / Android |

### NonFatalEvent
Emitted when `recordError(..., fatal: false)` or `recordFlutterError(...)` is called.

| Field | Source | Notes |
|-------|--------|-------|
| `exception` | Caught error object | |
| `stackTrace` | Call site stack trace | |
| `reason` | String label from `ErrorHandler.logError(message, ...)` | E.g., `"location_service: location disabled"` |
| `breadcrumbs` | Same log stream as CrashReport | |
| `customKeys` | Same key set as CrashReport | |

### Breadcrumb (log entry)
Each call to `FirebaseCrashlytics.instance.log(message)` appends one breadcrumb to the session's rolling buffer (max 64 entries, each max 1024 bytes).

**Breadcrumb categories added by this feature:**

| Category prefix | Trigger point |
|----------------|---------------|
| `[NAV]` | Screen navigation transitions |
| `[API]` | API call start and completion |
| `[BG]` | Background task / FCM handler entry and exit |
| `[LOC]` | Location permission state and result |
| `[CONTENT]` | Content sync start, result, and failure |
| `[DB]` | Database migration and significant query events |
| `[ADHKAR]` | Counter reset and reload events |
| `[MONITOR]` | App monitoring start/stop transitions |

Existing prefixes (`[INFO]`, `[EVENT]`, `[PERF]`, `[WARN]`, `[ERROR]`) are preserved.

### CustomKey Set (crash context snapshot)
Set via `FirebaseCrashlytics.instance.setCustomKey(key, value)`. Keys are overwritten on each state change; the last value before a crash is what appears in the report.

| Key | Type | Set When |
|-----|------|----------|
| `current_screen` | String | On navigation to a new screen |
| `last_api_op` | String | Before each API call (e.g., `"content_fetch"`) |
| `last_api_status` | String | After API call completes (e.g., `"success"` / `"error:404"`) |
| `bg_task` | String | On background FCM / isolate task entry |
| `onboarding_complete` | bool | After onboarding completion is stored |
| `firebase_init` | String | `"pending"` / `"success"` / `"failed"` |

### DebugSymbols (dSYM)
Not a runtime entity. Uploaded to Firebase Crashlytics at build time.

| Attribute | Value |
|-----------|-------|
| Format | dSYM bundle (DWARF) |
| Produced by | `DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym"` (already set) |
| Upload mechanism | Xcode Run Script build phase using `upload-symbols` CLI **[TO BE ADDED]** |
| Covers | First-party Swift/ObjC code in Runner + native plugins |

## No Schema Changes
This feature does not change any local database schema, SharedPreferences keys, or API contracts. All changes are additive instrumentation calls.
