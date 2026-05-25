# iOS Debug and Flow

## App entry flow (iOS)

1. **main()** → `WidgetsFlutterBinding.ensureInitialized()` → Hive init → **StorageService.init()** (only if not overlay launch).
2. **Overlay check** (`_checkIfOverlay`): Calls `MethodChannel('com.ahmed.hisn/overlay').invokeMethod('getBlockedPackage')`. On iOS this channel is not used for overlay launch (no Android overlay). Catch block ignores errors; returns `false` → normal app launch.
3. **runApp(HesnAppLoader())** → StorageService already initialized.
4. **HesnAppLoader.initState**: `_showOnboarding = !StorageService.isOnboardingComplete()`, `_initializeBackgroundServices()`, `StorageService.incrementAppLaunchCount()`.
5. **HesnAppLoader.build**: Builds **HesnApp**(showOnboarding: _showOnboarding). No localizations in loader.
6. **HesnApp.build**: MaterialApp with `home: showOnboarding ? OnboardingScreen() : HomeScreen()`, **localizationsDelegates: AppLocalizations.localizationsDelegates**, **locale** from settings.
7. **First frame**: If onboarding, **OnboardingScreen** builds. If localizations are not yet resolved, `AppLocalizations.of(context)` can be **null** → crash if `!` is used. **Fix**: null-check and show loading or use fallback.
8. **OnboardingScreen**: PageView with 5 pages. On "Next", `_pageController.nextPage()`. **PageController.page** can be **null** during transition → crash if `page!` is used. **Fix**: use `page ?? index.toDouble()`.
9. **Onboarding complete (iOS, no Family Controls)**: `AppConstants.useFamilyControls` is false → `Navigator.pushReplacement(HomeScreen())`. No AppSelectionScreen.
10. **HomeScreen**: Loads stats, last read verse, etc. **AppLocalizations.of(context)?.homeTagline** already fixed with fallback. **StorageService** uses `_nativePrefs!` and `_settingsBox!`; both are set in **StorageService.init()** before any screen; if init fails, app shows HesnAppLoader error.

## Method channels (iOS)

| Channel | Used in | iOS implementation |
|--------|--------|---------------------|
| `com.ahmed.hisn/overlay` | main (overlay check), InterventionOverlayScreen | Not used for overlay on iOS (no native overlay). Invoke may fail → caught. |
| `com.hesn.app/monitor` | main (pending nav, pending interrupt), AppMonitorService, OnboardingScreen (usage stats) | Runner AppDelegate sets up handlers. **checkPendingNavigation**, **triggerInterruptionOverlay** may or may not be implemented. **requestUsageStatsPermission** is Android-only → must not be called on iOS. |
| `com.hesn.app/content_notification` | main (_scheduleContentNotificationIfEligible) | AppDelegate has `content_notification` channel; scheduleContentNotification called from Dart. |
| `com.hesn.app/prayer` | PrayerService, PrayerServiceHelper | Implemented in Runner (if present). |

## Null-safety and crash risks (iOS)

- **AppLocalizations.of(context)!** in any screen that can build before localizations are ready → use `of(context) ?? fallback` or early return with loading.
- **PageController.page!** in OnboardingScreen → use `page ?? index.toDouble()`.
- **StorageService _nativePrefs! / _settingsBox!**: Only safe after **StorageService.init()** has run (HesnAppLoader waits for init before showing HesnApp). If init fails, loader shows error and does not navigate to Onboarding/Home.
- **PrayerTimesWidget**: Returns early if `_prayerTimes == null`, so `_prayerTimes!` in same build is safe.
- **Settings screen**: Many `AppLocalizations.of(context)!` → should use single l10n with null-check at top of build, or pass l10n into builders.
- **InterventionOverlayScreen**: Uses `_content!` and `_prayerTimes!` only after null checks or in code paths where content is set; ensure all paths guard.

## Platform guards

- **OnboardingScreen**: **requestUsageStatsPermission** calls `MethodChannel('com.hesn.app/monitor').invokeMethod('requestUsageStatsPermission')` → Android only. **Fix**: call only when `Platform.isAndroid`.
- **AppMonitorService.canDrawOverlays / hasUsageStatsPermission**: Already return false on exception (e.g. MissingPluginException on iOS). **requestOverlayPermission**: On iOS may throw; handler should catch.
- **main.dart**: **Platform.isIOS** used only for `_scheduleContentNotificationIfEligible` on pause → OK. **checkPendingNavigation** / **checkPendingInterrupt** run on all platforms; iOS may not implement → exceptions caught.

## Files to fix (summary)

1. **lib/screens/onboarding_screen.dart**: (a) l10n null-check + loading (done). (b) PageController.page null-safe (done). (c) _requestUsageStatsPermission: guard with Platform.isAndroid (done).
2. **lib/screens/settings_screen.dart**: AppLocalizations null-safe at build, all sections take l10n parameter, dialogs use null-check (done).
3. **lib/main.dart**: _checkIfOverlay already in try/catch; no change needed for iOS.
4. **lib/screens/home_screen.dart**: Footer tagline fallback (done). App icon cache: use null-safe access with local variable / IIFE so _appIconCache[packageName]! never used (done).
5. **lib/widgets/prayer_times_widget.dart**: _prayerTimes only used after null check; no change.
6. **lib/screens/qibla_screen.dart**: snapshot.data?.heading (done). ModalRoute.of(context)?.animation ?? AlwaysStoppedAnimation(1.0) (done).
7. **lib/screens/adhkar_screen.dart**: adhkarCategoryNames[category.id]?['ar'] and ?['en'] with fallbacks to category.nameAr / nameEn (done).
8. **lib/screens/intervention_overlay_screen.dart**: _handleNavigateToSource uses local `content = _content`; _buildNavigationButton uses local `content` and `prayerTimes`; transliteration uses `if (_content?.transliteration case final t?)` (done).
9. **lib/utils/performance_logger.dart**: `_queryTimes.putIfAbsent(...).add(ms)` to avoid force-unwrap (done).

## Notification-only build (no Family Controls)

- Build with: `--dart-define=HESN_USE_FAMILY_CONTROLS=false` (e.g. `flutter build ipa --dart-define=HESN_USE_FAMILY_CONTROLS=false`).
- **AppConstants.useFamilyControls** is then `false`. Flow:
  - **Onboarding**: On complete → `Navigator.pushReplacement(HomeScreen())` only (no AppSelectionScreen).
  - **Home**: Protected-apps section and "Add More Apps" are not shown (guarded by `if (AppConstants.useFamilyControls)`).
  - **AppMonitorService**: Family-controls-related methods return early when `!useFamilyControls`.
- Content notifications and prayer/adhkar features work as usual; only app-blocking / app-selection UI is disabled.

## Testing checklist (iOS)

- [ ] Cold start → Onboarding screen 1 → Next → screen 2 (no crash).
- [ ] Complete onboarding (no FC) → Home screen.
- [ ] Notification-only: Build with HESN_USE_FAMILY_CONTROLS=false; complete onboarding → Home directly (no App Selection).
- [ ] Open Settings → no crash (l10n available or fallback).
- [ ] Home screen with no stats → footer shows fallback tagline.
- [ ] Content notification (if enabled) → schedule from main on pause.
- [ ] Notification tap → contentNotificationDismissed handler.
