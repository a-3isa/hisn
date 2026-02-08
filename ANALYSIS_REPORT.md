# Hisn (حصن) – Project Analysis and Improvement Recommendations

## Executive Summary

**Hisn** is a Flutter-based Islamic productivity app (“Your Spiritual Fortress”) for Android and iOS. It offers Quran reading, Hisnul Muslim adhkar, prayer times, qibla, app-usage monitoring with intervention overlays, and content scheduling. The codebase uses a clear **feature-style layout** (screens, services, models, widgets, data), **singleton services**, **Hive + SharedPreferences + sqflite** for persistence, and **Get** (for Quran library DI). The app is functional and shows attention to performance (LRU caches, parallel init, lazy loading).

**Most critical findings:**

1. **Security: signing/credentials and keys in repo** – `.p8`, `.jks`, `.cer`, `.mobileprovision` (and similar) are not in `.gitignore` and risk being committed.
2. **Error handling not wired** – `ErrorHandler.initialize()` is never called, so Flutter/platform errors are not centralized or reported.
3. **Init failure handling** – If `StorageService.init()` or DB init fails, the app continues with limited or undefined behavior and no user-visible error.
4. **Sparse test coverage** – No tests for `DatabaseService`, `ContentScheduler`, `AppMonitorService`, or navigation; tests that exist don’t use a shared test harness.
5. **README and DX** – README is the default Flutter template; no setup, env, or build/deploy instructions.

---

## Weaknesses and Improvements

---

### [Security]: Sensitive and signing artifacts not ignored

**Severity:** Critical  
**Location:** Repository root, `.gitignore`

**Problem:**  
Files such as `AuthKey_2BWHTC2YG5.p8`, `development.cer`, `development (1).cer`, `*.mobileprovision`, and `upload-keystore.jks` appear under the project root. `.gitignore` does not list these patterns, so they can be committed and leak signing keys and provisioning data.

**Impact:**  
Exposure of Apple/Google signing credentials and provisioning profiles; risk of account abuse, revoked certs, and supply-chain issues.

**Suggested Improvement:**  
Add to `.gitignore` and ensure these files are never committed (if already in history, remove and rotate keys):

```gitignore
# Signing & credentials – do not commit
*.p8
*.p12
*.jks
*.keystore
*.cer
*.mobileprovision
*.certSigningRequest
```

**Implementation Priority:** Immediate

---

### [Error Handling]: ErrorHandler never initialized

**Severity:** High  
**Location:** `lib/utils/error_handler.dart`, `lib/main.dart`

**Problem:**  
`ErrorHandler.initialize()` sets `FlutterError.onError` and `PlatformDispatcher.instance.onError` for centralized error handling and logging, but it is never invoked. The utility exists but is unused.

**Impact:**  
Uncaught Flutter and async errors are not logged or reported in a consistent way; debugging and production diagnostics are harder.

**Suggested Improvement:**  
Call `ErrorHandler.initialize()` early in `main()` after `WidgetsFlutterBinding.ensureInitialized()`:

```dart
// lib/main.dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await ErrorHandler.initialize();  // Add this

  Get.put(InternetConnectionService(), permanent: true);
  // ... rest of init
}
```

**Implementation Priority:** Short-term

---

### [Reliability]: No user-visible handling when StorageService or DB init fails

**Severity:** High  
**Location:** `lib/main.dart` (HesnAppLoader, StorageService.init)

**Problem:**  
If `StorageService.init()` fails, the code only prints in debug and continues; `HesnAppLoader._initializeBackgroundServices()` catches errors and logs but does not set error state or show a retry/fatal screen. Database init is awaited inside that flow; failure leaves the app in an inconsistent state with no way for the user to retry or understand what went wrong.

**Impact:**  
Users may see blank screens, missing content, or crashes later with no explanation or recovery path.

**Suggested Improvement:**  
- In `main()`, on `StorageService.init()` failure: show a minimal error widget (e.g. “Unable to start app. Please try again.” with a retry that re-runs init), or exit with a clear message.  
- In `HesnAppLoader`, maintain an `_initError` state (e.g. `String?` or an enum). If background init fails, set it and have `build()` show a non-fullscreen banner or a dedicated “Something went wrong” screen with “Retry” that re-runs `_initializeBackgroundServices()` and clears the error on success.  
- Optionally use `DatabaseService().retryInitialization()` and `StorageService` re-init on retry.

**Implementation Priority:** Short-term

---

### [Code Quality]: Dead code and misleading comment in main.dart

**Severity:** Low  
**Location:** `lib/main.dart` around line 377

**Problem:**  
A standalone string expression is used as if it were a log message but it is not passed to `print` or any logger, so it has no effect and is dead code. The comment above “Retries multiple times” doesn’t match the loop (only one attempt).

```dart
'Navigating to Quran: Surah $surahId, Page $targetPage, UQ $ayahUniqueId';
```

And `_checkIfOverlay()` comment says “Retries up to 2 times” but the loop is `attempt < 1` (single attempt).

**Impact:**  
Confusing for maintainers; no actual logging where intended.

**Suggested Improvement:**  
- Replace with explicit logging, e.g. `if (kDebugMode) print('Navigating to Quran: ...');` or use `ErrorHandler.logInfo(...)`.  
- Fix the overlay check: either implement real retries (e.g. `attempt < 2`) or change the comment to “single attempt”.

**Implementation Priority:** Short-term

---

### [Code Quality]: Inconsistent use of ErrorHandler vs print

**Severity:** Medium  
**Location:** `lib/` (many services and screens)

**Problem:**  
The codebase uses raw `print()` and `kDebugMode` checks in many places. `ErrorHandler` provides `logError`, `logWarning`, `logInfo`, and `logPerformance` but is rarely used. This leads to inconsistent logging and no single place to plug in crash reporting or log levels.

**Impact:**  
Harder to add production logging or crash reporting; mixed patterns reduce maintainability.

**Suggested Improvement:**  
- Use `ErrorHandler.logError` / `logWarning` / `logInfo` for intentional logs (especially in services).  
- Keep `print` only for temporary local debugging, or wrap in a small “logger” that delegates to `ErrorHandler` in production.  
- In `ErrorHandler`, consider respecting a log level and, in release, forwarding errors to a reporting service (e.g. Firebase Crashlytics).

**Implementation Priority:** Short-term

---

### [Testing]: Critical paths untested

**Severity:** High  
**Location:** `test/`, `lib/services/database_service.dart`, `lib/services/content_scheduler.dart`, `lib/main.dart` navigation

**Problem:**  
There are tests for `StorageService`, `FrequencyManager`, `TimingService`, models, and one screen (`settings_screen_test`), but no tests for:
- `DatabaseService` (init, getSurahs, getVersesForPage, getCategoryByName, cache behavior)
- `ContentScheduler` (schedule logic, fallbacks)
- `AppMonitorService` (method channel handling, sync)
- Deep-link / overlay navigation in `main.dart` (`_handleNavigation` for quran/adhkar)

**Impact:**  
Regressions in DB, content scheduling, or overlay navigation are likely to go unnoticed until production.

**Suggested Improvement:**  
- **DatabaseService:** Use `sqflite_common_ffi` or an in-memory DB in tests; add tests for `initialize()`, `getSurahs()`, `getVersesForPage()`, `getCategoryByName()`, and cache hit/miss/clear.  
- **ContentScheduler:** Unit tests with mocked `StorageService`, `DatabaseService`, and `ContentManager` to assert scheduling order and fallbacks.  
- **Navigation:** Widget or integration tests that invoke `_handleNavigation` with canned args and assert the correct route/screen (or mock navigator and verify push arguments).  
- Add a `test_helpers` (or similar) module for shared mocks (e.g. in-memory Hive, fake SharedPreferences) to avoid duplicating setup (as in `storage_service_test.dart`).

**Implementation Priority:** Short-term

---

### [Documentation & DX]: README and setup instructions

**Severity:** Medium  
**Location:** `README.md`, repo root

**Problem:**  
README is the default Flutter “getting started” template. It does not describe Hisn, its features, or how to run/build the project (e.g. Flutter version, env vars, iOS/Android specifics, local SQLite assets).

**Impact:**  
New contributors and future maintainers lack a single place to understand the app and get it running.

**Suggested Improvement:**  
Update README to include:
- Short project description and main features.
- Prerequisites (Flutter SDK version from `pubspec.yaml`, e.g. 3.10.4).
- Clone, install dependencies (`flutter pub get`), run (`flutter run`).
- Notes on assets: `assets/content/*.sqlite` and any other required files.
- Optional: how to run tests, build release (e.g. `flutter build apk` / `flutter build ios`), and where to find signing/provisioning docs (without committing secrets).

**Implementation Priority:** Short-term

---

### [Architecture]: Tight coupling between main.dart and services

**Severity:** Medium  
**Location:** `lib/main.dart` (HesnAppLoader, _handleNavigation)

**Problem:**  
`main.dart` directly instantiates and awaits singletons (`StorageService`, `DatabaseService()`, `AppMonitorService()`, `ContentScheduler()`, `ContentInitializer()`, `AdhkarService()`, `FrequencyManager()`) and encodes all overlay navigation logic (quran vs adhkar, routes, DB calls) in `_handleNavigation`. This makes testing and reuse harder and bloats the main file.

**Impact:**  
Navigation and startup logic are hard to unit test; changing overlay behavior requires editing a large method in `main.dart`.

**Suggested Improvement:**  
- Extract overlay navigation into a dedicated class or module (e.g. `OverlayNavigationHandler`) that takes a `NavigatorState` (or a callback) and implements `handleNavigation(Map<String, dynamic> args)`. Test this class with a fake navigator.  
- Consider a small “composition root” or init runner that receives a list of “startup tasks” (StorageService.init, DB init, AppMonitor init, etc.) and runs them in order with a single place for error handling and retry. This keeps `main.dart` thin and makes startup testable.

**Implementation Priority:** Long-term

---

### [Performance]: DatabaseService.getSurahInfo does not use cached surah list

**Severity:** Low  
**Location:** `lib/services/database_service.dart` – `getSurahInfo(int surahId)`

**Problem:**  
`getSurahInfo` runs a DB query and returns a `SurahInfo` with placeholder English name (“Surah $surahId”) and no verse count or type. The app already has a cached full surah list from `getSurahs()` (static metadata + DB). Using that cache would avoid an extra query and give consistent names and metadata.

**Impact:**  
Unnecessary DB query on overlay navigation; possible inconsistency in surah names (e.g. “Surah 2” instead of “Al-Baqarah”) when coming from overlay.

**Suggested Improvement:**  
- Prefer cached list when available: if `_cachedSurahs != null`, find by `surahId` and return that `SurahInfo`.  
- Only call the current DB-based implementation when cache is not loaded (e.g. before first `getSurahs()` call).  
- Optionally ensure overlay flow triggers or awaits `getSurahs()` once early so cache is warm.

**Implementation Priority:** Short-term

---

### [Dependencies]: Get and Quran library coupling in main

**Severity:** Low  
**Location:** `lib/main.dart`, `pubspec.yaml`

**Problem:**  
`Get.put(InternetConnectionService(), permanent: true)` is in `main()` to satisfy a dependency of the internal Quran library (e.g. AudioCtrl). The app does not use Get for state management elsewhere; this is a one-off DI for a single package. The main app uses `ValueListenableBuilder` and direct service singletons.

**Impact:**  
Adds a global dependency (Get) for a local need; future readers may assume Get is the app’s state solution.

**Suggested Improvement:**  
- Document in code why Get is used (e.g. “Required by quran_library’s AudioCtrl”).  
- If the Quran library can be refactored to accept an interface or callback for “connectivity” instead of reading from Get, consider removing Get from the main app and passing the service in when opening the Quran/Audio UI.

**Implementation Priority:** Long-term

---

### [Linting]: avoid_print remains disabled

**Severity:** Low  
**Location:** `analysis_options.yaml`

**Problem:**  
`avoid_print: false` is set so `print` is allowed everywhere. Combined with heavy use of `print()` for logging, this encourages debug-only output that can slip into production and clutters the analyzer.

**Suggested Improvement:**  
- Re-enable `avoid_print: true` and replace intentional logs with `debugPrint` or a logger (e.g. `ErrorHandler.logInfo`).  
- Use `// ignore: avoid_print` only where you explicitly need a one-off debug line.

**Implementation Priority:** Short-term

---

## Kotlin (Android) Code Review – Flow and Logic

### Overview of Android Architecture

The Android side implements:

- **MainActivity** – Flutter host; registers method channels `com.hesn.app/monitor`, `com.hesn.app/prayer`, `com.hesn.app/stats`; handles intents (`INTERRUPT`, `navigateToContent`, `CLEAR_HEALTH_NOTIFICATION`); starts/stops `HesnMonitorService`; schedules `ServiceHealthWorker`.
- **HesnMonitorService** – Foreground service that polls `UsageStatsManager` every 500 ms to detect foreground app; if it’s a blocked app and session/cooldown allow, starts **OverlayService** with optional prefetched content and missed-prayer data.
- **OverlayService** – Shows a full-screen overlay (content card, swipe to dismiss, “Keep Reading” → launch app with navigation extras); updates user stats in SharedPreferences and sends `STATS_UPDATED` broadcast; dismiss broadcast tells `HesnMonitorService` to set `overlayShowing = false`.
- **ContentManager** – Singleton that picks Quran or Hisn (50/50), reads from copied SQLite DBs (`Quraan.sqlite`, `hisnul_muslim.sqlite`), respects prayer-time windows for morning/evening adhkar, supports favorites and sequential indices (`quran_content_index`, `hisn_content_index`).
- **BootReceiver** → **BootWorker** – On boot, schedules prayer alarms and **PeriodicReminderReceiver** via WorkManager (no direct service start, to satisfy Android 12+).
- **ServiceRestartReceiver** – Triggered by heartbeat alarm (5 min) and by task-removed; tries to restart `HesnMonitorService`.
- **ServiceHealthWorker** – Every 30 min checks if `HesnMonitorService` is running; if not, sets `service_needs_restart` and shows a “content” notification (using its own simplified content fetch, which **advances** `quran_content_index` / `hisn_content_index`).
- **PrayerSchedulerService** – One-shot foreground service that schedules exact alarms for prayer times then stops.
- **PrayerAlarmReceiver** – On alarm: reschedules +24h backup, checks completion flag, starts **AdhanService** or fallback notification.
- **AdhanService** – Foreground media service; plays `adhan.mp3` from assets, 15s limit, then detaches notification.

Shared state lives in **FlutterSharedPreferences** (keys with `flutter.` prefix): blocked apps, interval, last overlay time, user stats, prayer times, completion flags, content indices, adhkar counters.

---

### Kotlin: Weaknesses and Improvements

#### [Logic]: Duplicate content scheduling (Native vs Flutter)

**Severity:** Medium  
**Location:** `ContentManager.kt`, Flutter `ContentScheduler`, `HesnMonitorService.prefetchContent()`

**Problem:**  
Overlay content is chosen **only** on the native side: `HesnMonitorService` prefetches via `ContentManager.getContentWithMetadata()` (50/50 Quran/Hisn, native DB read). Flutter’s `ContentScheduler` also runs (50/50, different logic) and writes to `StorageService.saveNextScheduledContent()`. The overlay never uses Flutter’s scheduled content; it uses the native-prefetched payload. So two independent “schedulers” and indices can drift (e.g. native advances `quran_content_index`, Flutter doesn’t know).

**Impact:**  
“Continue reading” in Flutter may not match what was just shown on the overlay; indices can desync; duplicated logic to maintain.

**Suggested Improvement:**  
Either (a) make overlay content authorative from Flutter: have native overlay read “scheduled content” from SharedPreferences (e.g. a JSON blob written by Flutter) and only fall back to `ContentManager.getContentWithMetadata()` when missing; or (b) make native authorative: have Flutter read the last-shown content/metadata from a native-written key after overlay dismiss so UI and “last read” stay in sync. Prefer (a) so one place controls “what’s next.”

**Implementation Priority:** Short-term

---

#### [Bug]: ServiceHealthWorker advances content indices

**Severity:** Medium  
**Location:** `ServiceHealthWorker.kt` – `getQuranContent`, `getHisnContent`

**Problem:**  
When the health worker shows a “service stopped” notification, it calls `getContentFromStorage()` → `getQuranContent` / `getHisnContent`, which do `prefs.edit().putLong("flutter.quran_content_index", nextIndex).apply()` (and similarly for hisn). So every time the health notification is built, the global Quran/Hisn indices advance. That happens even though the user only sees a notification, not the overlay.

**Impact:**  
Next overlay or Flutter “continue reading” can skip verses/adhkar; progress and overlay content get out of sync.

**Suggested Improvement:**  
Do **not** advance indices in `ServiceHealthWorker`. Either use a read-only snapshot of content for the notification (e.g. current index for display only) or use a dedicated “health notification content” path that doesn’t touch `quran_content_index` / `hisn_content_index`.

**Implementation Priority:** Short-term

---

#### [Reliability]: Blocked-app list parsing is fragile

**Severity:** Medium  
**Location:** `HesnMonitorService.kt` – `loadBlockedApps()`

**Problem:**  
Blocked apps are stored as JSON array string. The code does `jsonString.replace("[", "").replace("]", "").replace("\"", "").split(",")` and then `filter { it.isNotEmpty }`. This breaks if a package name or app name contains commas or quotes (e.g. stored in a different format). Standard approach is to parse JSON with `org.json.JSONArray` or a proper parser.

**Impact:**  
Corrupted or unexpected list format can yield wrong packages (e.g. one package split into two), or empty list and no overlay.

**Suggested Improvement:**  
Parse with `JSONArray(jsonString)` and iterate to get strings; handle `null`/empty and non-array gracefully. Keep storing from Flutter as a JSON array of strings.

**Implementation Priority:** Short-term

---

#### [Logic]: Prayer completion key case sensitivity

**Severity:** Low  
**Location:** `OverlayService.kt` (missed prayers checkbox), `Constants.PrayerKeys.getCompletedKey`, `PrayerAlarmReceiver`

**Problem:**  
`getCompletedKey(today, prayerName)` uses `prayerName.lowercase()`. In OverlayService the key is built as `"flutter.prayer_completed_${today}_${pName.lowercase()}"`. Prayer names from `PrayerAlarmReceiver` and from `checkForIncompletePrayers()` are "Fajr", "Dhuhr", etc. So as long as both sides use the same casing when building the key (or both lowercase), it’s consistent. The code uses lowercase consistently; worth documenting so future code doesn’t use mixed case.

**Impact:**  
Low; currently consistent.

**Suggested Improvement:**  
Use `Constants.PrayerKeys.getCompletedKey(today, pName)` in OverlayService (line ~679) instead of building the string manually, so one place defines the key format.

**Implementation Priority:** Low

---

#### [Flow]: handleIntent(..., false) on first run

**Severity:** Low  
**Location:** `MainActivity.kt` – `configureFlutterEngine`, end of block

**Problem:**  
`handleIntent(intent, false)` is called at the end of `configureFlutterEngine` with the **initial** intent and `isNewIntent = false`. So for a cold start launched by “navigateToContent” (e.g. from overlay “Keep Reading”), the code stores args in `pendingNavigationArgs` and does **not** call `methodChannel?.invokeMethod("navigateToContent", args)` (because `isNewIntent` is false). That’s correct: Flutter will call `checkPendingNavigation` and get the args. But if the **initial** intent were `INTERRUPT`, we’d set `pendingInterruptAction = true` and never invoke `showInterruptionOverlay` until… we don’t. So for cold start with INTERRUPT, overlay wouldn’t show from Flutter unless Flutter also checks pending interrupt. Verify Flutter side actually calls `checkPendingInterrupt` and shows overlay when true; otherwise document or fix.

**Impact:**  
Cold start with INTERRUPT might not show overlay if Flutter doesn’t poll or check pending interrupt.

**Suggested Improvement:**  
Confirm Flutter `AppMonitorService` or main checks `checkPendingInterrupt` on startup and, if true, shows the interruption overlay. If not, add that or document that INTERRUPT is only for warm start.

**Implementation Priority:** Short-term (verify/fix)

---

#### [Code Quality]: Duplicate Quran/Hisn content logic in ServiceHealthWorker

**Severity:** Medium  
**Location:** `ServiceHealthWorker.kt` – `getQuranContent`, `getHisnContent`

**Problem:**  
`ServiceHealthWorker` reimplements a simplified version of “get one verse” / “get one adhkar” and advances indices. `ContentManager` already has full logic (chunks, prayer windows, favorites). Duplication increases risk of bugs (e.g. index advancement, as above) and schema/format drift.

**Suggested Improvement:**  
Use `ContentManager.getContentWithMetadata()` for the health notification body **without** advancing any index: e.g. add `ContentManager.getContentSnapshotForNotification(context)` that returns display text/reference only and does not write to prefs. Then remove index advancement from the worker.

**Implementation Priority:** Short-term

---

#### [Reliability]: OverlayService dismiss and stopSelf()

**Severity:** Low  
**Location:** `OverlayService.kt` – `dismiss()`, `dismissInstant()`

**Problem:**  
After removing the view and sending the broadcast, the code sets `dismissInProgress = false` and calls `stopSelf()`. If the system is under load, the service might be killed before the broadcast is processed. Setting `overlayShowing = false` in `HesnMonitorService` depends on that broadcast. So there’s a small window where the overlay is gone but the monitor still thinks it’s showing. The 2s lockout in the monitor mitigates re-show. Acceptable but could be documented.

**Impact:**  
Rarely, overlay could be re-triggered within 2s if broadcast is delayed; lockout reduces likelihood.

**Suggested Improvement:**  
Keep current logic; add a short comment that the 2s lockout in HesnMonitorService is the safeguard for broadcast delay. Optionally, have OverlayService send the broadcast **before** removing the view so the monitor updates earlier.

**Implementation Priority:** Low

---

#### [Maintainability]: Magic numbers and key strings

**Severity:** Low  
**Location:** Various Kotlin files

**Problem:**  
Some keys are in `Constants`/`Constants.PrefKeys`/`PrayerKeys`, but `ContentManager` and others still use raw `"flutter.hisn_content_index"`, `"flutter.quran_content_index"`, `"flutter.adhkar_counters_json"`, `"app_language"`. Prayer completion key is built in one place (`getCompletedKey`); others are scattered.

**Suggested Improvement:**  
Centralize in `Constants` (e.g. `CONTENT_INDEX_QURAN`, `CONTENT_INDEX_HISN`, `ADHKAR_COUNTERS_JSON`, `APP_LANGUAGE`) and use them everywhere so renames and prefix changes are in one place.

**Implementation Priority:** Low

---

### Kotlin: Flow Summary (High Level)

1. **App start** – MainActivity created; Flutter engine starts; method channels registered; `handleIntent(intent, false)` runs (cold intent). If intent was `navigateToContent`, args stored in `pendingNavigationArgs`. Flutter later calls `checkPendingNavigation` and receives them.
2. **Resume** – If `service_needs_restart`, MainActivity starts HesnMonitorService; schedules ServiceHealthWorker; registers STATS_UPDATED receiver.
3. **HesnMonitorService** – Foreground; loads blocked list; starts polling thread. Each tick: get foreground app (UsageStatsManager); if blocked and not same-session and not showing overlay and throttle/lockout OK → prefetch content (if null), then start OverlayService with optional prefetched content and missed prayers; set overlayShowing = true; clear prefetch and prefetch next.
4. **OverlayService** – Starts foreground; shows overlay; user swipes (recordInteraction(closedApp=false), dismiss) or taps “Keep Reading” (recordInteraction(closedApp=true), navigateToContent(), dismiss). On dismiss, sends ACTION_OVERLAY_DISMISSED; removes view; stopSelf().
5. **Navigate to content** – OverlayService builds intent with action `navigateToContent`, extras (contentType, surahId, ayahNum, categoryName, adhkarId). MainActivity (warm or cold) stores args; if warm, invokes `navigateToContent` on channel; if cold, Flutter calls `checkPendingNavigation` and gets args.
6. **Prayer flow** – BootWorker / Flutter starts PrayerSchedulerService; it schedules exact alarms and exits. At prayer time, PrayerAlarmReceiver runs; if not completed, starts AdhanService (or fallback notification). User marks complete in overlay or app; key `flutter.prayer_completed_<date>_<name>`.
7. **Service recovery** – Task removed or heartbeat alarm → ServiceRestartReceiver starts HesnMonitorService. ServiceHealthWorker (30 min) checks; if service dead, sets flag and shows notification (without advancing content indices, after fix).

---

## Prioritized Action Items

1. **[Critical]** Add `.gitignore` entries for `*.p8`, `*.jks`, `*.cer`, `*.mobileprovision`, and ensure these files are not in version history; rotate any exposed keys. (Est. effort: 1–2 hours.)

2. **[High]** Wire `ErrorHandler.initialize()` in `main()` and add a user-visible error/retry path when `StorageService.init()` or DB init fails. (Est. effort: 4–8 hours.)

3. **[High]** Add unit tests for `DatabaseService` (with in-memory or test DB) and for `ContentScheduler` with mocks. (Est. effort: 1–2 days.)

4. **[High]** Extract overlay navigation from `main.dart` into a testable handler and add tests for navigation args. (Est. effort: 4–6 hours.)

5. **[Medium]** Replace ad-hoc `print` logging in services with `ErrorHandler` (or a small logger) and document logging strategy. (Est. effort: 4–6 hours.)

6. **[Medium]** Update README with project description, prerequisites, setup, run, and test instructions. (Est. effort: 2–3 hours.)

7. **[Medium]** Fix dead navigation log and overlay retry comment in `main.dart`; make `getSurahInfo` use cached surah list where possible. (Est. effort: 1–2 hours.)

8. **[Low]** Enable `avoid_print` in `analysis_options.yaml` and fix violations. (Est. effort: 2–4 hours.)

9. **[Low]** Document Get usage for Quran library and consider long-term decoupling. (Est. effort: 1 hour doc; refactor optional.)

10. **[High – Kotlin]** Stop advancing `quran_content_index` / `hisn_content_index` in `ServiceHealthWorker`; use read-only content for the health notification. (Est. effort: 1–2 hours.)

11. **[Medium – Kotlin]** Parse blocked-apps list with `JSONArray` in `HesnMonitorService.loadBlockedApps()`. (Est. effort: ~30 min.)

12. **[Medium – Kotlin]** Unify overlay content source: either Flutter-scheduled content in SharedPreferences or a single native-only scheduler; avoid two independent schedulers. (Est. effort: 4–6 hours.)

13. **[Low – Kotlin]** Use `Constants.PrayerKeys.getCompletedKey()` in OverlayService; centralize pref key strings in `Constants`. (Est. effort: ~1 hour.)

---

## Remaining Gaps and Weak Points

*Summary of what is still missing or weak after implemented fixes (as of last review).*

### Still open (high impact)

- **Security** – Ensure signing/credentials (`.p8`, `.jks`, `.cer`, `.mobileprovision`) are in `.gitignore` and not in history; rotate if ever committed.
- **Logging** – Print migration not done: many services still use `print()`; `avoid_print` remains off. Prefer `debugPrint` / `ErrorHandler` and a single logging strategy.
- **Test depth** – New tests cover overlay handler, DatabaseService (clearCache, retry, stats), and ContentScheduler (hasScheduledContent, schedule). Still missing: in-memory DB tests for DatabaseService, AppMonitorService/method-channel tests, broader ContentScheduler scenarios, shared test harness (e.g. test_helpers).

### Still open (medium / low)

- **main.dart** – Dead navigation log string and overlay-retry comment were called out; verify both are fixed or document.
- **Get / Quran** – Document why Get is used (Quran library); long-term decoupling optional.
- **Kotlin** – OverlayService: use `Constants.PrayerKeys.getCompletedKey()` for prayer-completed key; document 2s lockout as safeguard for overlay-dismiss broadcast delay.
- **Juz/Hezb UI** – `juzStartPages` was removed; surah detail uses `_approxJuzStartPage(juz)` (~20 pages per juz). When quarter data has no page, displayed “Page X” is approximate only.

### Addressed by prior work

- ErrorHandler init, init-failure retry screen, getSurahInfo cache, overlay navigation extraction, cold-start interrupt check, README, Kotlin: ServiceHealthWorker read-only content, Constants for pref keys, blocked-apps JSONArray parsing, Flutter scheduled_content sync, ContentManager snapshot for notification.
- SurahDetailScreen removed; Quran navigation uses SurahScreen from overlay and bookmarks. main.dart overlay comment fixed; Get documented. Kotlin: 2s lockout documented in HesnMonitorService. test/helpers/test_helpers.dart added. .gitignore: *.certSigningRequest.
- **Overlay reliability**: HesnMonitorService now has overlay-state recovery (25s timeout): if dismiss broadcast is never received (e.g. OverlayService killed), `overlayShowing` is reset so overlays can show again. On show failure, `overlayShowing` is set to false. **Navigation speed**: Flutter pending-navigation delay reduced 100ms→50ms; cold-start interrupt delay 150ms→80ms.

---

## Positive Aspects

1. **Structured layout** – Clear separation into `lib/screens`, `lib/services`, `lib/models`, `lib/widgets`, `lib/data`, and `lib/utils` makes the app easy to navigate and scale.

2. **Performance awareness** – `DatabaseService` uses LRU caches for verses by page/surah and adhkar by category, lazy DB init, parallel startup where possible, and slow-query logging. Surah list is cached permanently.

3. **Persistence and sync** – Dual use of Hive (Flutter) and SharedPreferences (native bridge) for settings, blocked apps, and overlay state is well thought out; sync to native for Android AccessibilityService and iOS App Group is explicit and documented.

4. **Localization** – `l10n` with AR/EN `.arb` and `AppLocalizations` is in place; theme and locale are driven by `AppSettings` and `ValueListenableBuilder`.

5. **Analysis and tooling** – `analysis_options.yaml` enables a solid set of lint rules (e.g. `unawaited_futures`, `avoid_void_async`, `prefer_const_constructors`), and the project uses `flutter_lints` and custom rules for reliability.

6. **Android flow and resilience** – Kotlin side clearly separates monitoring (HesnMonitorService), overlay (OverlayService), and content (ContentManager); uses foreground services, heartbeat/task-removed restart, and WorkManager for boot and health checks; session and throttle logic avoid overlay spam; prefetched content enables fast overlay display.

---

*Report generated for the Hisn codebase. Priorities and estimates can be adjusted based on team capacity and product roadmap.*
