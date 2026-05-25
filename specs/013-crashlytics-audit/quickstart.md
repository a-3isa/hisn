# Quickstart: Crashlytics Full-Coverage Audit & Fix

**Branch**: `013-crashlytics-audit` | **Date**: 2026-04-02

## What This Feature Does

Closes observability gaps in the existing Firebase Crashlytics setup so that the maximum number of real-world bugs are visible in the crash dashboard — particularly on iOS. No new packages are required. All changes are additive.

## Key Changes

1. **dSYM upload** — adds a Run Script build phase to the iOS Xcode project so native stack traces are readable.
2. **Custom keys** — adds `setCustomKey` calls at key state transitions (screen, API op, background task, Firebase init state).
3. **Breadcrumb coverage** — converts unconditional `print()` calls in service files to `ErrorHandler.logInfo()` so they appear in Crashlytics reports.
4. **Background FCM handler** — wraps the top-level handler in `runZonedGuarded` to capture errors.
5. **Location service** — replaces bare `print()` calls for permission states with `ErrorHandler.logInfo()`.

## Verification Steps

### 1. Confirm global error handlers are active (existing, should still pass)

In a release build, trigger a widget build error and confirm it appears in the Crashlytics dashboard as a fatal event.

### 2. Confirm dSYM upload works

After a release iOS build, check the Crashlytics dashboard — native stack frames should show function names and line numbers, not memory addresses.

### 3. Confirm custom keys appear in reports

Trigger any crash or non-fatal event. Open the Crashlytics report and verify the "Custom Keys" section contains entries for `current_screen`, `last_api_op`, `firebase_init`.

### 4. Confirm breadcrumb coverage

Navigate through: Home → Content screen → trigger a non-fatal error. In the Crashlytics report, verify breadcrumbs include `[NAV]`, `[API]`, and `[CONTENT]` prefix entries.

### 5. Confirm no debug noise

Run in debug mode and verify no events appear in Crashlytics (collection is disabled).

## Files Changed

| File | Change Type |
|------|-------------|
| `lib/utils/error_handler.dart` | Add `setCustomKey` helper; add `logBreadcrumb` for navigation |
| `lib/main.dart` | Wrap background FCM handler in `runZonedGuarded`; add `setCustomKey` for firebase_init state |
| `lib/services/location_service.dart` | Replace bare `print()` with `ErrorHandler.logInfo()` |
| `lib/services/content_initializer.dart` | Replace unconditional `print()` on important states with `ErrorHandler.logInfo()` |
| `lib/services/adhkar_service.dart` | Replace unconditional `print()` on counter events with gated `if (kDebugMode)` |
| `lib/services/app_monitor_service.dart` | Replace unconditional `print()` on monitoring state with `ErrorHandler.logInfo()` for state transitions |
| `lib/services/database_service.dart` | Replace unconditional `print()` on migrations with `ErrorHandler.logInfo()`; keep verbose query logs debug-gated |
| `ios/Runner.xcodeproj/project.pbxproj` | Add Crashlytics Run Script build phase for dSYM upload |

## No Breaking Changes

All changes are additive. No existing behavior, data, or API contract is modified.
