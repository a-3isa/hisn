# Research: Crashlytics Full-Coverage Audit & Fix

**Branch**: `013-crashlytics-audit` | **Date**: 2026-04-02

## Findings from Codebase Audit

### 1. Firebase / Crashlytics Initialization

**Decision**: Firebase initialization is intentionally deferred to after `runApp()` (inside `_HesnAppLoaderState._initializeBackgroundServices()`). This is a deliberate design to prevent splash screen blocking.

**Implication**: `ErrorHandler.initialize()` runs before Firebase is ready, so `_tryConfigureCrashlyticsCollection()` short-circuits (Firebase.apps is empty). Collection mode is configured lazily the first time a log/error is triggered after Firebase is ready. This is acceptable but has a narrow window (startup errors before Firebase init completes) where Crashlytics is not yet active.

**Rationale**: Accepted trade-off. Startup errors between `ErrorHandler.initialize()` and Firebase init are captured in the `runZonedGuarded` zone and will be reported once Crashlytics becomes available — or queued by the SDK.

---

### 2. Global Dart Error Handlers — STATUS: Complete

All four global error channels are wired in `lib/utils/error_handler.dart`:

| Handler | Wired? | Notes |
|---------|--------|-------|
| `FlutterError.onError` | YES | Routes to `recordFlutterFatalError` |
| `PlatformDispatcher.instance.onError` | YES | Routes to `reportFatalError` |
| `runZonedGuarded` | YES | In `main()`, routes to `reportFatalError` |
| Isolate error listener | YES | `RawReceivePort` on `Isolate.current` |

No gaps in global handler coverage.

---

### 3. dSYM / Symbol Upload — STATUS: MISSING (Critical Gap)

**Finding**: `DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym"` is set in the Xcode project for all build configurations, meaning dSYM files ARE generated on release builds. However, there is NO Crashlytics Run Script build phase in `ios/Runner.xcodeproj/project.pbxproj`. The grep for `upload-symbols`, `run_symbol_upload`, `Crashlytics`, `UPLOAD_SYMBOLS` returned only 4 generic Firebase references — none are a build phase script.

**Impact**: Native iOS crashes will show as unreadable memory addresses in the Crashlytics dashboard.

**Fix**: Add a Run Script build phase to the Xcode project (or document the `upload-symbols` CLI command for the CI pipeline). The Firebase CLI approach via `codemagic.yaml` is also viable.

---

### 4. `setCustomKey` Usage — STATUS: MISSING (High Gap)

**Finding**: Zero calls to `FirebaseCrashlytics.instance.setCustomKey(...)` anywhere in the codebase (confirmed by grep). No custom state context is attached to crash reports.

**Impact**: When a crash occurs, the report contains only the stack trace and generic breadcrumb logs. There is no indication of which screen the user was on, what the last successful operation was, or what data was being processed.

**Fix**: Add `setCustomKey` calls at key state transitions (screen navigation, API call start/end, background task entry/exit, onboarding step, prayer time calculation result).

---

### 5. Breadcrumb Quality — STATUS: Partial

**Finding**: `ErrorHandler.logInfo/logEvent/logWarning/logError` all call `FirebaseCrashlytics.instance.log(message)` via `_logToCrashlytics`. So breadcrumbs ARE being emitted. However:
- Info/event logs are tagged with `[INFO]`, `[EVENT]`, `[PERF]`, `[WARN]`, `[ERROR]` prefixes — this is adequate signal.
- Critical flows that currently only `print()` (not via `ErrorHandler`) produce NO breadcrumbs in Crashlytics. These include:
  - `location_service.dart` lines 50, 63, 74 — location permission states
  - `adhkar_service.dart` — 10+ unconditional `print()` calls (counter resets, loads)
  - `app_monitor_service.dart` — 15+ unconditional `print()` calls (monitoring state)
  - `content_initializer.dart` lines 25, 41, 48, 55, 63, 67 — content sync states
  - `database_service.dart` lines 206, 221, 235, 259, 369, 389, 431, 478 — migration/query logs

**Fix**: Convert important `print()` calls in the above files to `ErrorHandler.logInfo()` so they produce Crashlytics breadcrumbs. Low-signal verbose logs can remain as `if (kDebugMode) print(...)` only.

---

### 6. Background FCM Handler — STATUS: Weak

**Finding**: `_firebaseMessagingBackgroundHandler` (top-level in `main.dart`) re-initializes Firebase but does NOT call `ErrorHandler.initialize()`. It only `debugPrint`s. If the handler itself throws, the error escapes unreported.

**Fix**: Wrap the handler body in `runZonedGuarded` to catch and report exceptions.

---

### 7. iOS AppDelegate — STATUS: Acceptable (with dSYM caveat)

**Finding**: AppDelegate calls `GeneratedPluginRegistrant.register(with: self)` first, then sets up method channels, then calls `super.application(...)`. Firebase iOS plugin installs its native signal handlers when the Dart `Firebase.initializeApp()` call triggers the native bridge. This is the standard Flutter plugin pattern.

No direct `FirebaseCrashlytics` import is needed in AppDelegate for native crash capture — the plugin handles this. The only gap is the missing dSYM upload step.

---

### 8. Silent Swallowed Errors — STATUS: Acceptable

**Finding**: Several catch blocks use `} catch (_) {}` pattern:
- `error_handler.dart` line 185: inside the isolate error handler — correct, avoids recursive crashes.
- `firebase_service.dart` line 84: `ensureHealthCheckTopicSubscribed().catchError((_) {})` — topic subscription is advisory, swallowing is acceptable.
- `prayer_service.dart` line 364: `} catch (_) {}` — needs inspection.

Most service-layer catch blocks route to `ErrorHandler.logError`. No systematic error swallowing detected.

---

### 9. Non-Fatal vs Fatal Classification — STATUS: Correct

`ErrorHandler.logError` accepts a `fatal` parameter. Fatal errors go to `recordFlutterFatalError` / `recordError(..., fatal: true)`. Non-fatal errors go to `recordFlutterError` / `recordError(..., fatal: false)`. The distinction is correctly used throughout the codebase.

---

## Summary of Gaps by Priority

| Priority | Gap | File(s) |
|----------|-----|---------|
| Critical | No dSYM upload build phase in Xcode | `ios/Runner.xcodeproj/project.pbxproj` |
| High | Zero `setCustomKey` calls — no crash context | All services, main.dart |
| Medium | `location_service` uses bare `print()` for location errors | `lib/services/location_service.dart` |
| Medium | `adhkar_service`, `app_monitor_service`, `content_initializer`, `database_service` use unconditional `print()` | Multiple service files |
| Medium | Background FCM handler not wrapped in zone/error handler | `lib/main.dart` |
| Low | `content_initializer` content sync states not in Crashlytics logs | `lib/services/content_initializer.dart` |
