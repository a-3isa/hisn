// lib/main.dart
// Hesn - Your Spiritual Fortress
// Main entry point for the application

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_library/quran.dart';

// Firebase is initialized by FirebaseService after the first frame; the
// background message handler intentionally does not initialize it.
import 'package:firebase_messaging/firebase_messaging.dart';

import 'l10n/generated/app_localizations.dart';

import 'utils/constants.dart';
import 'utils/themes.dart';
import 'utils/error_handler.dart';
import 'utils/performance_logger.dart';
import 'injection.dart';
import 'services/services.dart';
import 'services/database_service.dart';
import 'models/app_settings.dart';
import 'models/blocked_app.dart';
import 'models/content_item.dart';
import 'services/content_scheduler.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/intervention_overlay_screen.dart';
import 'providers/app_state_providers.dart';
import 'services/overlay_navigation_handler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Background message handler (must be top-level function)
/// Background FCM handler.
///
/// Deliberately does no Firebase initialization. The only supported message
/// type (`health_check`) is handled entirely by the native [FCMService], so the
/// Dart side has nothing to do here beyond debug visibility.
///
/// `Firebase.initializeApp()` used to run here on every background push. In a
/// background process on a low-end device that component graph initialization
/// does blocking disk I/O on the main thread, which is the
/// `ComponentMonitor.processRegistrar` / `File.exists` signature behind the ANR
/// cluster in Crashlytics. Keeping this handler trivial removes that work.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await runZonedGuarded(
    () async {
      if (kDebugMode) {
        debugPrint('========================================');
        debugPrint('[Background] FCM BACKGROUND MESSAGE');
        debugPrint('[Background]    MessageId: ${message.messageId}');
        debugPrint('[Background]    Data: ${message.data}');
        debugPrint(
          '[Background]    WARNING: App was terminated - native FCMService handles this',
        );
        debugPrint('========================================');
      }
    },
    (error, stack) {
      ErrorHandler.reportFatalError(
        'Background FCM handler error',
        error: error,
        stackTrace: stack,
      );
    },
  );
}

/// Main entry point for the Hesn app.
///
/// CRITICAL: This function MUST always reach runApp() to dismiss the native
/// splash screen. Every await is wrapped in a timeout and every section has a
/// catch-all so that no exception or deadlock can prevent the first frame.
///
/// StorageService.init() is intentionally NOT called here — it is called once
/// inside HesnAppLoader._initializeBackgroundServices() which runs AFTER the
/// first frame is scheduled. This avoids a SharedPreferences deadlock when the
/// process is reused by HesnMonitorService (stopWithTask=false).
void main() {
  runZonedGuarded(
    () async {
      await _bootstrapApp();
    },
    (error, stackTrace) {
      ErrorHandler.reportFatalError(
        'Uncaught zone fatal error',
        error: error,
        stackTrace: stackTrace,
      );
    },
  );
}

Future<void> _bootstrapApp() async {
  // Ensure Flutter binding is initialized
  WidgetsFlutterBinding.ensureInitialized();

  // ── Phase 1: Error handling (instant, no I/O) ──
  try {
    await ErrorHandler.initialize();
  } catch (_) {
    // Non-fatal: continue without custom error handler
  }

  // ── Phase 2: UI configuration (no disk I/O, safe) ──
  // NOTE: Firebase init is intentionally NOT here. Firebase.initializeApp() can
  // block for several seconds on warm starts (fresh Dart isolate, engine
  // recreated) and would prevent runApp() from being called, keeping the native
  // splash screen alive indefinitely. It is now deferred to
  // _initializeBackgroundServices() which runs AFTER the first frame.
  //
  // SystemChrome calls are wrapped with a short timeout. On warm starts the
  // Android main thread may be briefly busy (HesnMonitorService processing a
  // broadcast/alarm), causing platform channel calls to queue. Without a
  // timeout, either of these awaits could hang indefinitely and prevent
  // runApp() from ever being called — keeping the native splash visible forever.
  try {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]).timeout(const Duration(seconds: 2));
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
    ).timeout(const Duration(seconds: 2));
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  } catch (e) {
    ErrorHandler.logError('SystemChrome setup failed', error: e);
    // Will be retried inside _initializeBackgroundServices() after first frame.
  }

  // ── Phase 3: Dependency injection (no disk I/O) ──
  try {
    if (kDebugMode) debugPrint('[Main] Startup: configureDependencies begin');
    await configureDependencies().timeout(const Duration(seconds: 5));
    if (kDebugMode) debugPrint('[Main] Startup: configureDependencies done');
  } catch (e) {
    ErrorHandler.logError('configureDependencies failed/timed out', error: e);
  }

  // NOTE: StorageService.init() is NOT called here. It was previously called
  // with a 3s timeout which could deadlock when HesnMonitorService holds the
  // SharedPreferences lock. Initialization now happens once in
  // HesnAppLoader._initializeBackgroundServices() AFTER the first frame is
  // scheduled, so the splash screen is guaranteed to dismiss.

  // ── Phase 4: ALWAYS call runApp ──
  // Default to showing onboarding (safe fallback); the real state is loaded
  // in HesnAppLoader._initializeBackgroundServices().
  if (kDebugMode) debugPrint('[Main] Startup: calling runApp');
  runApp(
    const ProviderScope(child: HesnAppLoader(initialShowOnboarding: true)),
  );
}

/// Initial loader widget that handles background service initialization
/// Renders the main app IMMEDIATELY without waiting
class HesnAppLoader extends StatefulWidget {
  const HesnAppLoader({super.key, this.initialShowOnboarding = true});

  final bool initialShowOnboarding;

  @override
  State<HesnAppLoader> createState() => _HesnAppLoaderState();
}

class _HesnAppLoaderState extends State<HesnAppLoader> {
  late bool _showOnboarding;
  String? _initError;
  bool _isRetrying = false;
  bool _isClearingData = false;
  bool _didRecordMainAppOpen = false;
  bool _didRecordAppLaunch = false;
  // True until StorageService determines the correct onboarding state (TIER 1).
  // During this window we show a dark screen matching the native splash so
  // Flutter's first frame is indistinguishable from the native splash — no
  // white flash and no incorrect OnboardingScreen→HomeScreen flicker.
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _showOnboarding = widget.initialShowOnboarding;
    _initializeBackgroundServices();
  }

  Future<void> _initializeBackgroundServices() async {
    final perfLogger = PerformanceLogger();
    perfLogger.startPhase('Background Init');

    try {
      // ── Firebase (fire-and-forget — never blocks the main init chain) ──
      ErrorHandler.setKey('firebase_init', 'pending');
      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );
      unawaited(
        FirebaseService()
            .safeInitialize()
            .timeout(const Duration(seconds: 10))
            .then((_) => ErrorHandler.setKey('firebase_init', 'success'))
            .catchError((Object e) {
              ErrorHandler.setKey('firebase_init', 'failed');
              ErrorHandler.logError(
                'Firebase/FCM deferred init failed',
                error: e,
              );
            }),
      );

      // ══════════════════════════════════════════════════════════════════
      // TIER 1 — Critical: StorageService must succeed before anything else
      // ══════════════════════════════════════════════════════════════════
      if (!StorageService.isInitialized) {
        await _runInitStep(
          'StorageService.init',
          timeout: const Duration(seconds: 10),
          action: () => StorageService.init(),
          failOpen:
              true, // Fail-open: if storage times out, continue with memory defaults to avoid splash freeze
        );
      }
      // Transition to the correct screen immediately after storage is ready.
      // Guard: if StorageService failed-open, use safe defaults instead of
      // calling methods that throw StateError when _nativePrefs is null.
      bool showOnboarding;
      AppSettings settings;
      List<BlockedApp> blockedApps;

      if (StorageService.isInitialized) {
        showOnboarding = !StorageService.isOnboardingComplete();
        ErrorHandler.setKey('onboarding_complete', !showOnboarding);
        ErrorHandler.setKey(
          'current_screen',
          showOnboarding ? 'onboarding' : 'home',
        );
        if (mounted && _showOnboarding != showOnboarding) {
          setState(() => _showOnboarding = showOnboarding);
        } else {
          _showOnboarding = showOnboarding;
        }
        if (!_didRecordAppLaunch) {
          await StorageService.incrementAppLaunchCount();
          _didRecordAppLaunch = true;
        }
        if (!_didRecordMainAppOpen) {
          await StorageService.incrementReviewMainAppOpenCount();
          _didRecordMainAppOpen = true;
        }

        settings = StorageService.loadSettings();
        blockedApps = StorageService.loadBlockedApps();
        ErrorHandler.logInfo(
          'Loaded ${blockedApps.length} blocked apps from storage',
        );
      } else {
        // StorageService failed-open: skip onboarding, use defaults
        ErrorHandler.logWarning(
          'StorageService not initialized — using safe defaults',
        );
        showOnboarding = false;
        settings = const AppSettings();
        blockedApps = [];
      }

      // TIER 1 complete: onboarding state is now known.
      // Lift the dark loading screen so the correct screen (home or onboarding)
      // renders immediately — no white flash, no wrong-screen flicker.
      if (mounted && _isInitializing) {
        setState(() => _isInitializing = false);
      }

      // ══════════════════════════════════════════════════════════════════
      // TIER 2 — Heavy operations run IN PARALLEL instead of sequentially.
      //
      // Previously these ran one-after-another:
      //   QuranLibrary.init (12s) → AppMonitorService (6+6+4=16s)
      //   → DatabaseService (30s) = 58s worst-case.
      //
      // Now they overlap, so worst-case wall time = max(12,16,30) = 30s.
      // ══════════════════════════════════════════════════════════════════
      await Future.wait([
        // QuranLibrary init
        _runInitStep(
          'QuranLibrary.init',
          timeout: const Duration(seconds: 15),
          action: () => QuranLibrary.init(),
        ),

        // AppMonitorService cluster: initialize → startMonitoring → logHealth
        // These must run sequentially within the group but can overlap with
        // QuranLibrary and DatabaseService.
        () async {
          await _runInitStep(
            'AppMonitorService.initialize',
            timeout: const Duration(seconds: 6),
            action: () => AppMonitorService().initialize(blockedApps),
          );
          if (blockedApps.isNotEmpty) {
            await _runInitStep(
              'AppMonitorService.startMonitoring',
              timeout: const Duration(seconds: 6),
              action: () => AppMonitorService().startMonitoring(),
            );
          }
          await _runInitStep(
            'AppMonitorService.logNativeServiceHealthSnapshot',
            timeout: const Duration(seconds: 4),
            action: () => AppMonitorService().logNativeServiceHealthSnapshot(),
          );
        }(),

        // DatabaseService initialization (asset copy + migration)
        _runInitStep(
          'DatabaseService.initialize',
          timeout: const Duration(seconds: 30),
          action: () => DatabaseService().initialize(),
        ),
      ]);

      // ══════════════════════════════════════════════════════════════════
      // TIER 3 — Light parallel init (depends on DB + Quran being ready)
      // ══════════════════════════════════════════════════════════════════
      await Future.wait([
        _runInitStep(
          'ContentInitializer.loadLocalContent',
          timeout: const Duration(seconds: 8),
          action: () => ContentInitializer().loadLocalContent(),
        ),
        _runInitStep(
          'FrequencyManager.initialize',
          timeout: const Duration(seconds: 5),
          action: () => Future(
            () => FrequencyManager().initialize(
              settings.interruptionIntervalMinutes,
            ),
          ),
        ),
        _runInitStep(
          'AdhkarService.initialize',
          timeout: const Duration(seconds: 8),
          action: () => AdhkarService().initialize(),
        ),
      ]);

      // Sync settings to native (non-blocking, best-effort)
      unawaited(
        _runInitStep(
          'StorageService.saveSettings',
          timeout: const Duration(seconds: 4),
          action: () => StorageService.saveSettings(settings),
        ).catchError((_) {}),
      );

      perfLogger.endPhase('Background Init');

      // Post-init tasks
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await _runInitStep(
            'ContentScheduler.scheduleNextContent',
            timeout: const Duration(seconds: 8),
            action: () => ContentScheduler().scheduleNextContent(),
          );

          // Safety-net: If native used fallback content, the flag will be true.
          // Trigger a SECOND refill immediately and clear the flag.
          if (StorageService.contentNeedsRefill) {
            if (kDebugMode) {
              debugPrint(
                '[Main] Native supply depleted; triggering second refill',
              );
            }
            await _runInitStep(
              'ContentScheduler.scheduleNextContent.refill',
              timeout: const Duration(seconds: 8),
              action: () => ContentScheduler().scheduleNextContent(force: true),
            );
            await _runInitStep(
              'StorageService.clearContentNeedsRefill',
              timeout: const Duration(seconds: 4),
              action: () => StorageService.clearContentNeedsRefill(),
            );
          }
        });
      }

      if (mounted) setState(() => _initError = null);
      ErrorHandler.logInfo('Background services initialized successfully');
    } on TimeoutException catch (e, st) {
      ErrorHandler.logError(
        'Background init timed out',
        error: e,
        stackTrace: st,
      );
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _initError = 'startup_timeout';
        });
      }
    } catch (e, st) {
      ErrorHandler.logError('Background init failed', error: e, stackTrace: st);
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _initError = e.toString();
        });
      }
    }
  }

  Future<T?> _runInitStep<T>(
    String stepName, {
    required Future<T> Function() action,
    required Duration timeout,
    bool failOpen = true,
  }) async {
    final startedAt = DateTime.now().millisecondsSinceEpoch;
    if (kDebugMode) {
      debugPrint('[Main][Init] $stepName start');
    }
    try {
      final result = await action().timeout(timeout);
      final elapsedMs = DateTime.now().millisecondsSinceEpoch - startedAt;
      if (kDebugMode) {
        debugPrint('[Main][Init] $stepName done in ${elapsedMs}ms');
      }
      return result;
    } on TimeoutException catch (e, st) {
      final elapsedMs = DateTime.now().millisecondsSinceEpoch - startedAt;
      ErrorHandler.logError(
        '$stepName timed out after ${elapsedMs}ms',
        error: e,
        stackTrace: st,
      );
      if (!failOpen) rethrow;
      return null;
    } catch (e, st) {
      final elapsedMs = DateTime.now().millisecondsSinceEpoch - startedAt;
      ErrorHandler.logError(
        '$stepName failed after ${elapsedMs}ms',
        error: e,
        stackTrace: st,
      );
      if (!failOpen) rethrow;
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show a dark screen matching the native splash while TIER 1 init runs.
    // This prevents two visible artifacts:
    //   1. The white flash from NormalTheme being applied before Flutter renders.
    //   2. The brief flicker of OnboardingScreen when onboarding is already done.
    if (_isInitializing) {
      return const ColoredBox(
        color: Color(0xFF0A1128),
        child: SizedBox.expand(),
      );
    }

    if (_initError != null && !_isRetrying) {
      return MaterialApp(
        theme: ThemeData.dark(),
        locale: StorageService.settingsNotifier.value.appLanguage != null
            ? Locale(StorageService.settingsNotifier.value.appLanguage!)
            : null,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context);
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 48,
                        color: Colors.orange,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l10n?.startupErrorTitle ?? 'Unable to Start App',
                        style: Theme.of(context).textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _getUserFriendlyError(_initError!, l10n),
                        style: Theme.of(context).textTheme.bodySmall,
                        textAlign: TextAlign.center,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _isRetrying || _isClearingData
                                ? null
                                : () async {
                                    setState(() {
                                      _isRetrying = true;
                                      _isInitializing = true;
                                    });
                                    // Reset stale initialization states before retrying
                                    StorageService.resetForRetry();
                                    DatabaseService().retryInitialization();
                                    AdhkarService().resetForRetry();
                                    await _initializeBackgroundServices();
                                    if (mounted) {
                                      setState(() => _isRetrying = false);
                                    }
                                  },
                            icon: _isRetrying
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.refresh),
                            label: Text(
                              _isRetrying
                                  ? (l10n?.startupRetrying ?? 'Retrying...')
                                  : (l10n?.startupRetry ?? 'Retry'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          TextButton.icon(
                            onPressed: _isRetrying || _isClearingData
                                ? null
                                : () => _showClearDataAndRetryDialog(context),
                            icon: _isClearingData
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.delete_sweep),
                            label: Text(
                              l10n?.startupClearDataRetry ??
                                  'Clear Data & Retry',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
    }
    return HesnApp(showOnboarding: _showOnboarding);
  }

  /// Clear all app data and retry initialization (for persistent failures)
  Future<void> _showClearDataAndRetryDialog(BuildContext innerContext) async {
    final l10n = AppLocalizations.of(innerContext);
    final confirmed = await showDialog<bool>(
      context: innerContext,
      builder: (ctx) => AlertDialog(
        title: Text(l10n?.startupClearDataRetryTitle ?? 'Clear Data & Retry?'),
        content: Text(
          l10n?.startupClearDataRetryContent ??
              'This will delete all app data (settings, statistics, bookmarks, blocked apps) and try again. '
                  'You will need to complete setup again. Use this only if Retry keeps failing.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n?.cancel ?? 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n?.startupClearDataRetry ?? 'Clear Data & Retry'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isClearingData = true);
    try {
      await StorageService.clearAll();
      DatabaseService().retryInitialization();
      AdhkarService().resetForRetry();
      _showOnboarding = true;
      await _initializeBackgroundServices();
      if (mounted) setState(() => _initError = null);
    } catch (e, st) {
      ErrorHandler.logError(
        'Clear data & retry failed',
        error: e,
        stackTrace: st,
      );
      if (mounted) setState(() => _initError = e.toString());
    } finally {
      if (mounted) setState(() => _isClearingData = false);
    }
  }

  /// Convert technical error messages to user-friendly text
  String _getUserFriendlyError(String error, AppLocalizations? l10n) {
    final lowerError = error.toLowerCase();
    if (lowerError.contains('database') || lowerError.contains('sqlite')) {
      return l10n?.startupErrorDatabase ??
          'Unable to load app data. Please try again. If the problem persists, try restarting your device.';
    }
    if (lowerError.contains('storage') || lowerError.contains('hive')) {
      return l10n?.startupErrorStorage ??
          'Unable to access app storage. Please check your device storage and try again.';
    }
    if (lowerError.contains('permission') || lowerError.contains('access')) {
      return l10n?.startupErrorPermission ??
          'App needs permission to function properly. Please grant required permissions in settings.';
    }
    if (lowerError.contains('network') || lowerError.contains('connection')) {
      return l10n?.startupErrorNetwork ??
          'Connection issue detected. Please check your internet connection and try again.';
    }
    return l10n?.startupErrorGeneric ??
        'An error occurred while starting the app. Please try again. If the problem continues, try restarting the app or your device.';
  }
}

/// Root widget for the Hesn application
/// Global route observer for screens to subscribe to navigation events.
final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();

class HesnApp extends ConsumerStatefulWidget {
  final bool showOnboarding;

  const HesnApp({super.key, this.showOnboarding = false});

  @override
  ConsumerState<HesnApp> createState() => _HesnAppState();
}

class _HesnAppState extends ConsumerState<HesnApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  static const platform = MethodChannel('com.ahmed.app/monitor');
  static const _contentNotificationChannel = MethodChannel(
    'com.ahmed.app/content_notification',
  );
  final String _startupTraceToken = DateTime.now().microsecondsSinceEpoch
      .toString();
  String? _latestNativeStartupTraceToken;
  late bool _lastKnownOnboardingComplete;
  bool _isCheckingPendingNavigation = false;
  final Set<String> _handledNavigationTraceTokens = <String>{};
  AppLifecycleState? _lastLifecycleState;

  @override
  void initState() {
    super.initState();
    _lastKnownOnboardingComplete = !widget.showOnboarding;
    if (kDebugMode) {
      debugPrint('[Main][StartupTrace:$_startupTraceToken] HesnApp initState');
    }
    WidgetsBinding.instance.addObserver(this);
    _setupMethodChannel();
    _setupContentNotificationChannel();
    _setupAnnouncementTapHandlers();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // 008-app-review-popup: count only when returning from background (not on first resumed after cold start)
    final prev = _lastLifecycleState;
    _lastLifecycleState = state;
    if (state == AppLifecycleState.resumed &&
        (prev == AppLifecycleState.paused ||
            prev == AppLifecycleState.inactive)) {
      unawaited(StorageService.incrementReviewMainAppOpenCount());
    }

    if (state == AppLifecycleState.resumed) {
      // Ensure FCM health_check topic is subscribed (retry if initial sub failed)
      FirebaseService().ensureHealthCheckTopicSubscribed().catchError((_) {});
      // Warm intent fallback: drain any native-queued startup navigation.
      unawaited(_checkPendingNavigation(source: 'lifecycle_resumed'));
      if (Platform.isIOS) {
        // T013: Refresh App Group with latest content/interval so next cold start has current data (US2)
        _writeContentNotificationToAppGroupOnResume().catchError((_) {});
        // Clear the "showing" flag so the next background cycle reschedules.
        // The pending notification is cancelled natively in applicationDidBecomeActive;
        // without clearing this flag here any auto-dismissed banner would leave it
        // stuck at true and suppress all future background notifications.
        StorageService.setContentNotificationShowing(false).catchError((_) {});
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // iOS: only schedule on truly-backgrounded (paused). Scheduling on
      // inactive fires with a 1s delay while the app is still transitioning,
      // so willPresent intercepts it and it shows as a foreground banner instead
      // of a proper background notification.
      if (Platform.isIOS && state == AppLifecycleState.paused) {
        // Schedule a batch of future reminders so delivery survives app force-quit
        // (a single-shot notification stopped once the app was killed).
        _scheduleContentNotificationBatchIfEligible();
      }

      // Clear non-essential caches on pause to manage memory (T045)
      DatabaseService().clearNonEssentialCaches();
    } else if (state == AppLifecycleState.detached) {
      // T045: Low memory - trim caches; content pre-scheduling does not run (paused).
      // Prayer scheduler (native) remains active; non-critical content scheduling paused.
      DatabaseService().trimCaches();
    }
  }

  // ── T013: Announcement deep link routing (014-admin-announcements) ──

  /// Sets up FCM notification tap handlers for announcement broadcasts.
  ///
  /// When the user taps an announcement notification:
  /// - If the notification carries a non-empty `deepLink` in its data payload,
  ///   the URL is opened via the platform browser / app store.
  /// - If no deep link is present, the app opens to its home screen (default
  ///   Flutter behavior — no additional navigation needed).
  void _setupAnnouncementTapHandlers() {
    FirebaseService().initialized
        .timeout(const Duration(seconds: 15))
        .then((_) {
          _setupAnnouncementTapHandlersAfterFirebase();
        })
        .catchError((Object e) {
          ErrorHandler.logError(
            '[Main][Announcements] Firebase not ready for tap handlers',
            error: e,
          );
        });
  }

  void _setupAnnouncementTapHandlersAfterFirebase() {
    // Handle taps when app is in background or closed (cold start)
    FirebaseMessaging.instance
        .getInitialMessage()
        .then((message) {
          if (message != null) {
            _handleAnnouncementDeepLink(message, source: 'getInitialMessage');
          }
        })
        .catchError((Object e) {
          ErrorHandler.logError(
            '[Main][Announcements] getInitialMessage error',
            error: e,
          );
        });

    // Handle taps when app is already running in the background
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handleAnnouncementDeepLink(message, source: 'onMessageOpenedApp');
    });
  }

  /// Extracts `deepLink` from an FCM message data payload and launches it.
  ///
  /// Only processes messages from the `announcements` FCM topic
  /// (identified by `data['type']` being a known announcement type).
  /// Other notification types are ignored so existing navigation flows
  /// are not affected.
  void _handleAnnouncementDeepLink(
    RemoteMessage message, {
    required String source,
  }) {
    final data = message.data;
    final type = data['type'];

    // Only handle announcement notifications (review_request / event / general)
    const knownTypes = {'review_request', 'event', 'general'};
    if (!knownTypes.contains(type)) return;

    // On Android, handleIntent() in MainActivity intercepts the notification tap
    // and launches the URL natively before Flutter renders. It writes a flag to
    // FlutterSharedPreferences so we don't double-launch the same URL here.
    if (source == 'getInitialMessage' && Platform.isAndroid) {
      final handled =
          StorageService.prefsInstance?.getBool(
            'announcement_deeplink_handled',
          ) ??
          false;
      if (handled) {
        StorageService.prefsInstance?.remove('announcement_deeplink_handled');
        if (kDebugMode) {
          debugPrint(
            '[Main][Announcements] deepLink already handled natively — skipping ($source)',
          );
        }
        return;
      }
    }

    final deepLink = data['deepLink'] as String?;
    if (kDebugMode) {
      debugPrint(
        '[Main][Announcements] tap $source '
        'type=$type deepLink=${deepLink ?? "(none)"}',
      );
    }

    if (deepLink != null && deepLink.isNotEmpty) {
      final uri = Uri.tryParse(deepLink);
      if (uri != null) {
        launchUrl(uri, mode: LaunchMode.externalApplication).catchError((
          Object e,
        ) {
          ErrorHandler.logError(
            '[Main][Announcements] launchUrl failed for $deepLink',
            error: e,
          );
          return false;
        });
      }
    }
    // No deepLink → app opens to home (default FCM tap behavior, no extra nav needed)
  }

  void _setupContentNotificationChannel() {
    _contentNotificationChannel.setMethodCallHandler((call) async {
      if (call.method != 'contentNotificationTapped' &&
          call.method != 'contentNotificationDismissed') {
        return null;
      }

      // "tapped" → user opened the notification → navigate to content
      // "dismissed" → user swiped it away → no navigation
      final navigateToContent = call.method == 'contentNotificationTapped';
      await _onContentNotificationConsumed(
        navigateToContent: navigateToContent,
        callArguments: call.arguments,
      );
      return null;
    });
  }

  Future<void> _onContentNotificationConsumed({
    required bool navigateToContent,
    dynamic callArguments,
  }) async {
    try {
      // Android progression is native-owned (single consumer).
      if (Platform.isAndroid) {
        await StorageService.reloadNativePrefsForLastRead();
        await Future.delayed(const Duration(milliseconds: 50));
      } else {
        // iOS flow keeps Flutter-managed refill behavior.
        await StorageService.clearScheduledContent();
        await ContentScheduler().scheduleNextContent(
          force: true,
          refillOnly: true,
          refillOnlyAfterQuran: false,
        );
        if (Platform.isIOS && AppConstants.useFamilyControls) {
          final refreshed = StorageService.getNextScheduledContent();
          if (refreshed != null) {
            await AppMonitorService().syncAyahDataToAppGroup(refreshed);
          }
        }
      }

      await StorageService.setLastContentNotificationDismissTime(
        DateTime.now().millisecondsSinceEpoch,
      );
      await StorageService.setContentNotificationShowing(false);

      if (!navigateToContent) {
        await StorageService.clearContentNotificationNavigationArgs();
        if (kDebugMode) {
          debugPrint('[Main] Content notification cleared (no navigation)');
        }
        return;
      }

      // T040: Navigate to the content that was shown (use userInfo from notification tap, else stored)
      final passedArgs = callArguments as Map?;
      Map<String, dynamic>? navArgs;
      if (passedArgs != null && passedArgs.isNotEmpty) {
        navArgs = Map<String, dynamic>.from(passedArgs);
      } else {
        navArgs = StorageService.getContentNotificationNavigationArgs();
      }
      if (navArgs != null) {
        await StorageService.clearContentNotificationNavigationArgs();
        final normalized = _normalizeContentNotificationNavArgs(navArgs);
        if (Platform.isIOS &&
            (normalized['contentType'] as String?) == 'quran') {
          final surahId = normalized['surahId'] as int?;
          final ayahNum = normalized['ayahNum'] as int?;
          if (surahId != null &&
              ayahNum != null &&
              surahId > 0 &&
              ayahNum > 0) {
            await StorageService.setLastReadFromVerse(
              surah: surahId,
              ayah: ayahNum,
            );
          }
        }
        await _handleNavigation(normalized);
      }
      if (kDebugMode) {
        debugPrint(
          '[Main] Content notification dismissed; navigated to content',
        );
      }
    } finally {
      ref.invalidate(lastReadCardProvider);
    }
  }

  // Superseded by _scheduleContentNotificationBatchIfEligible (batch scheduling).
  // Retained as a single-shot reference; not called.
  // ignore: unused_element
  Future<void> _scheduleContentNotificationIfEligible() async {
    try {
      final settings = StorageService.loadSettings();
      final intervalMinutes = settings.contentNotificationIntervalMinutes;
      if (intervalMinutes <= 0) return;
      await StorageService.recoverStaleContentNotificationShowing(
        intervalMinutes: intervalMinutes,
      );
      if (StorageService.getContentNotificationShowing()) return;
      final lastDismiss =
          StorageService.getLastContentNotificationDismissTime();
      final now = DateTime.now().millisecondsSinceEpoch;
      final intervalMs = intervalMinutes * 60 * 1000;
      final elapsedMs = lastDismiss > 0 ? now - lastDismiss : intervalMs;
      final remainingMs = elapsedMs >= intervalMs ? 0 : intervalMs - elapsedMs;
      var content = StorageService.getNextScheduledContent();
      if (content == null) {
        await ContentScheduler().scheduleNextContent();
        content = StorageService.getNextScheduledContent();
      }
      if (content == null) return;

      // Store the content ID and navigation info that will be shown in notification
      final notificationContentId = content.id;
      final navigationArgs = <String, dynamic>{
        'contentType': content.isQuran ? 'quran' : 'hisn',
      };
      if (content.isQuran && content.surahId != null) {
        navigationArgs['surahId'] = content.surahId;
        if (content.ayahNum != null) {
          navigationArgs['ayahNum'] = content.ayahNum;
        }
      } else if (content.isSupplication) {
        navigationArgs['categoryName'] = content.categoryName;
        if (content.adhkarId > 0) {
          navigationArgs['adhkarId'] = content.adhkarId;
        }
      }

      // Clear and refill; for Quran, refill does exactly one advance
      await StorageService.clearScheduledContent();
      await StorageService.addToRecentlyShownIds(notificationContentId);
      await StorageService.setContentNotificationNavigationArgs(navigationArgs);
      await ContentScheduler().scheduleNextContent(
        force: true,
        refillOnly: true,
        refillOnlyAfterQuran: content.isQuran,
      );

      // Get the newly scheduled content to display in notification
      final scheduledContent = StorageService.getNextScheduledContent();
      if (scheduledContent == null) return;

      // Build title and body from the NEWLY scheduled content.
      // Title = reference (short, always visible in the banner).
      // Body  = Arabic text, capped at 120 chars so it fits without hiding
      //         the reference or cutting the banner awkwardly.
      const kMaxBodyChars = 120;
      final rawArabic = (scheduledContent.arabic ?? '').replaceAll(
        RegExp(r'[()]'),
        '',
      );
      final truncatedArabic = rawArabic.length > kMaxBodyChars
          ? '${rawArabic.substring(0, kMaxBodyChars)}\u2026'
          : rawArabic;
      var title = scheduledContent.reference.isNotEmpty
          ? scheduledContent.reference.replaceAll(RegExp(r'[()]'), '')
          : (scheduledContent.isQuran ? 'القرآن الكريم' : 'حِصْن المُسلم');
      var body = truncatedArabic;

      var delaySeconds = remainingMs > 0
          ? (remainingMs / 1000).ceilToDouble()
          : 1.0;
      if (delaySeconds < 1) delaySeconds = 1;
      // In debug mode, cap delay so you can test without waiting (e.g. 5 seconds)
      if (kDebugMode && delaySeconds > 5) {
        delaySeconds = 5;
        debugPrint(
          '[Main] Debug: content notification delay capped to 5s for testing',
        );
      }
      await _contentNotificationChannel
          .invokeMethod('scheduleContentNotification', {
            'title': title,
            'body': body,
            'delaySeconds': delaySeconds.round(),
            'intervalMinutes': intervalMinutes,
            'interruptionIntervalMinutes': settings.interruptionIntervalMinutes,
            'lastDismissTime': lastDismiss,
            'contentType': scheduledContent.isQuran ? 'quran' : 'hisn',
            'surahId': scheduledContent.surahId,
            'ayahNum': scheduledContent.ayahNum,
            'endAyahNum': scheduledContent.endAyahNum,
            'reference': scheduledContent.reference,
            'adhkarId': scheduledContent.adhkarId,
            'categoryName': scheduledContent.categoryName,
          });
      await StorageService.setContentNotificationShowing(true);
      if (kDebugMode) {
        debugPrint(
          '[Main] Scheduled content notification (iOS) in ${delaySeconds.round()}s',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[Main] Content notification schedule error: $e',
        error: e,
      );
    }
  }

  /// Schedule a batch of future content notifications (iOS).
  ///
  /// iOS has no native consumer that advances the cursor or reschedules, so a
  /// single notification stopped firing once the app was force-quit. This
  /// pre-schedules up to [batchCount] reminders spaced one interval apart; iOS
  /// keeps delivering them even while the app is killed. The Quran cursor is
  /// advanced in Flutter between items so each reminder is a distinct chunk
  /// (fixing the "same ayahs repeat" bug), and only enabled content types are
  /// selected and recorded as allowed (fixing "zekr despite Quran-only").
  Future<void> _scheduleContentNotificationBatchIfEligible() async {
    try {
      final settings = StorageService.loadSettings();
      final intervalMinutes = settings.contentNotificationIntervalMinutes;
      if (intervalMinutes <= 0) return;
      await StorageService.recoverStaleContentNotificationShowing(
        intervalMinutes: intervalMinutes,
      );

      final allowedTypes = <String>[
        if (settings.isQuranEnabled) 'quran',
        if (settings.isAdhkarEnabled) 'hisn',
      ];
      if (allowedTypes.isEmpty) return; // No content type enabled.

      final isArabic = settings.appLanguage == 'ar';

      // Discard any pre-existing scheduled content whose type is no longer
      // enabled (e.g. adhkar left over after switching to Quran-only) so the
      // first batch item respects current settings too.
      final existing = StorageService.getNextScheduledContent();
      if (existing != null &&
          !allowedTypes.contains(existing.isQuran ? 'quran' : 'hisn')) {
        await StorageService.clearScheduledContent();
      }

      final lastDismiss =
          StorageService.getLastContentNotificationDismissTime();
      final now = DateTime.now().millisecondsSinceEpoch;
      final intervalMs = intervalMinutes * 60 * 1000;
      final elapsedMs = lastDismiss > 0 ? now - lastDismiss : intervalMs;
      final remainingMs = elapsedMs >= intervalMs ? 0 : intervalMs - elapsedMs;
      var baseDelaySec = remainingMs > 0 ? (remainingMs / 1000).ceil() : 1;
      if (baseDelaySec < 1) baseDelaySec = 1;
      // In debug, fire the first one quickly so you can test without waiting.
      if (kDebugMode && baseDelaySec > 5) baseDelaySec = 5;

      const int batchCount =
          16; // iOS allows 64 pending; leave room for prayers.
      final intervalSec = intervalMinutes * 60;
      final items = <Map<String, dynamic>>[];
      String? firstContentId;

      for (int k = 0; k < batchCount; k++) {
        var content = StorageService.getNextScheduledContent();
        if (content == null) {
          await ContentScheduler().scheduleNextContent(
            force: true,
            refillOnly: true,
          );
          content = StorageService.getNextScheduledContent();
        }
        if (content == null) break;

        // Match Android: strip parentheses for adhkar only, keep Quran verbatim,
        // and show the full text (no truncation — iOS expands like BigTextStyle).
        final raw = content.arabic ?? '';
        final body = content.isQuran
            ? raw
            : raw.replaceAll(RegExp(r'[()]'), '');
        // Title = localized content name (Android parity + localization fix);
        // reference goes to the subtitle line, kept verbatim like Android's summary.
        final title = content.isQuran
            ? (isArabic ? 'القرآن الكريم' : 'The Noble Qur’an')
            : (isArabic ? 'حِصْن المُسلم' : 'Hisn al-Muslim');
        final subtitle = content.reference;

        final userInfo = <String, dynamic>{
          'type': 'content_reminder',
          'contentType': content.isQuran ? 'quran' : 'hisn',
        };
        if (content.isQuran) {
          if (content.surahId != null) userInfo['surahId'] = content.surahId;
          if (content.ayahNum != null) userInfo['ayahNum'] = content.ayahNum;
          if (content.endAyahNum != null) {
            userInfo['endAyahNum'] = content.endAyahNum;
          }
        } else {
          if (content.categoryName.isNotEmpty) {
            userInfo['categoryName'] = content.categoryName;
          }
          if (content.adhkarId > 0) userInfo['adhkarId'] = content.adhkarId;
        }
        if (content.reference.isNotEmpty) {
          userInfo['reference'] = content.reference;
        }

        items.add({
          'title': title,
          'subtitle': subtitle,
          'body': body,
          'delaySeconds': baseDelaySec + k * intervalSec,
          'userInfo': userInfo,
        });

        firstContentId ??= content.id;
        // Advance the cursor in Flutter (no native consumer on iOS) and rotate
        // to the next item for the following slot.
        await _advanceIosQuranCursorPast(content);
        await StorageService.clearScheduledContent();
        await ContentScheduler().scheduleNextContent(
          force: true,
          refillOnly: true,
        );
      }

      if (items.isEmpty) return;

      // Record only the soonest item as recently-shown (parity with the prior
      // single-shot path); the cursor + sequential indices handle in-batch variety.
      if (firstContentId != null) {
        await StorageService.addToRecentlyShownIds(firstContentId);
      }

      // Persist navigation args for the soonest reminder so a tap still routes.
      final firstUserInfo = items.first['userInfo'] as Map<String, dynamic>;
      await StorageService.setContentNotificationNavigationArgs(
        Map<String, dynamic>.from(firstUserInfo)..remove('type'),
      );

      await _contentNotificationChannel
          .invokeMethod('scheduleContentNotificationBatch', {
            'items': items,
            'allowedTypes': allowedTypes,
            'intervalMinutes': intervalMinutes,
            'interruptionIntervalMinutes': settings.interruptionIntervalMinutes,
            'lastDismissTime': lastDismiss,
            'showDuringUsage': settings.showOverlayDuringUsage,
          });
      await StorageService.setContentNotificationShowing(true);
      if (kDebugMode) {
        debugPrint(
          '[Main] Scheduled ${items.length} content notifications (iOS batch)',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[Main] Content notification batch error: $e',
        error: e,
      );
    }
  }

  /// Advance the iOS Quran content cursor past the given chunk so the next
  /// scheduled item is a different verse range. No-op for non-Quran content.
  Future<void> _advanceIosQuranCursorPast(ContentItem content) async {
    try {
      if (!content.isQuran) return;
      final surah = content.surahId;
      final endAyah = content.endAyahNum ?? content.ayahNum;
      if (surah == null || endAyah == null) return;
      final globalIndex = StorageService.calculateGlobalIndex(surah, endAyah);
      await StorageService.updatePrefetchIndex((globalIndex + 1) % 6236);
    } catch (_) {
      // Best-effort; a failed advance only risks a repeated verse, not a crash.
    }
  }

  /// T013: Write latest content/interval to App Group on resume so next cold start has current data (US2)
  Future<void> _writeContentNotificationToAppGroupOnResume() async {
    try {
      final settings = StorageService.loadSettings();
      final intervalMinutes = settings.contentNotificationIntervalMinutes;
      // T012: showOverlayDuringUsage passed for during-usage notifications
      if (intervalMinutes <= 0) return;
      // Keep native's replay guard in sync with current content-type settings.
      unawaited(
        _contentNotificationChannel
            .invokeMethod('setAllowedContentTypes', {
              'allowedTypes': <String>[
                if (settings.isQuranEnabled) 'quran',
                if (settings.isAdhkarEnabled) 'hisn',
              ],
            })
            .catchError((_) {}),
      );
      final lastDismiss =
          StorageService.getLastContentNotificationDismissTime();
      var content = StorageService.getNextScheduledContent();
      if (content == null) {
        await ContentScheduler().scheduleNextContent();
        content = StorageService.getNextScheduledContent();
      }
      if (content == null) return;
      final isArabic = settings.appLanguage == 'ar';
      final title = content.isQuran
          ? (isArabic
                ? '\u0627\u0644\u0642\u0631\u0622\u0646 \u0627\u0644\u0643\u0631\u064A\u0645'
                : 'The Noble Qur\u2019an')
          : (isArabic
                ? '\u062D\u0650\u0635\u0652\u0646 \u0627\u0644\u0645\u064F\u0633\u0644\u0645'
                : 'Hisn al-Muslim');
      // Match Android: strip parentheses for adhkar only; keep Quran verbatim.
      final rawArabic = content.arabic ?? '';
      final arabic = content.isQuran
          ? rawArabic
          : rawArabic.replaceAll(RegExp(r'[()]'), '');
      final body =
          arabic +
          (content.reference.isNotEmpty ? '\n${content.reference}' : '');
      final args = <String, dynamic>{
        'title': title,
        'body': body,
        'intervalMinutes': intervalMinutes,
        'interruptionIntervalMinutes': settings.interruptionIntervalMinutes,
        'lastDismissTime': lastDismiss,
        'showDuringUsage': settings.showOverlayDuringUsage,
        'contentType': content.isQuran ? 'quran' : 'hisn',
        'surahId': content.surahId,
        'ayahNum': content.ayahNum,
        'endAyahNum': content.endAyahNum,
        'reference': content.reference,
        'adhkarId': content.adhkarId,
        'categoryName': content.categoryName,
      };
      await _contentNotificationChannel.invokeMethod(
        'writeContentNotificationToAppGroup',
        args,
      );
    } catch (e) {
      ErrorHandler.logError(
        '[Main] writeContentNotificationToAppGroup error: $e',
        error: e,
      );
    }
  }

  void _setupMethodChannel() {
    if (kDebugMode) {
      debugPrint(
        '[Main][StartupTrace:${_activeStartupTraceToken()}] _setupMethodChannel begin',
      );
    }
    // Register callback with AppMonitorService which manages the MethodChannel
    AppMonitorService().onNavigationRequested = (args) {
      _handleNavigation(args);
    };

    // Note: We don't set a separate handler here because AppMonitorService
    // already sets one for the 'com.ahmed.app/monitor' channel.
    // Setting another one would overwrite it (or be overwritten).

    // Check for pending navigation (cold start from overlay "Keep Reading")
    // and pending INTERRUPT (cold start) — both wrapped in unawaited() with
    // timeout to prevent blocking initState(). On cold starts triggered by
    // HesnMonitorService, the native side may be busy handling an
    // accessibility event, causing the platform channel to queue the message
    // and the Dart side to hang indefinitely.
    unawaited(
      _checkPendingNavigation(
        source: 'startup',
        withStartupDelay: true,
      ).timeout(const Duration(seconds: 5)).catchError((Object e) {
        ErrorHandler.logError(
          '[Main] _checkPendingNavigation timed out/failed on startup',
          error: e,
        );
      }),
    );
    unawaited(
      _checkPendingInterrupt().timeout(const Duration(seconds: 5)).catchError((
        Object e,
      ) {
        ErrorHandler.logError(
          '[Main] _checkPendingInterrupt timed out/failed on startup',
          error: e,
        );
      }),
    );
  }

  static const int _kPendingNavMaxRetries = 10;
  static const Duration _kPendingNavRetryDelay = Duration(milliseconds: 100);
  static const int _kLauncherResetMaxRetries = 10;
  static const Duration _kLauncherResetRetryDelay = Duration(milliseconds: 100);
  static const int _kHandledTraceTokenCacheLimit = 64;

  String _activeStartupTraceToken([Map<String, dynamic>? args]) {
    final nativeToken = args?['startupTraceToken']?.toString();
    if (nativeToken != null && nativeToken.isNotEmpty) {
      _latestNativeStartupTraceToken = nativeToken;
    }
    return _latestNativeStartupTraceToken ?? _startupTraceToken;
  }

  Future<bool> _safeReadOnboardingComplete(String traceToken) async {
    try {
      if (!StorageService.isInitialized) {
        await StorageService.init().timeout(const Duration(seconds: 2));
      }
      final onboardingComplete = StorageService.isOnboardingComplete();
      _lastKnownOnboardingComplete = onboardingComplete;
      return onboardingComplete;
    } catch (e) {
      final fallbackOnboardingComplete = _lastKnownOnboardingComplete;
      if (kDebugMode) {
        debugPrint(
          '[Main][StartupTrace:$traceToken] onboarding read failed; defaulting to ${fallbackOnboardingComplete ? 'home' : 'onboarding'}: $e',
        );
      }
      return fallbackOnboardingComplete;
    }
  }

  Future<void> _checkPendingNavigation({
    required String source,
    bool withStartupDelay = false,
  }) async {
    if (_isCheckingPendingNavigation) {
      if (kDebugMode) {
        debugPrint(
          '[Main][StartupTrace:${_activeStartupTraceToken()}] checkPendingNavigation skipped ($source): already running',
        );
      }
      return;
    }
    _isCheckingPendingNavigation = true;
    try {
      final traceToken = _activeStartupTraceToken();
      // Delay only on startup so first frame is scheduled and navigator key is attached.
      if (withStartupDelay) {
        await Future.delayed(const Duration(milliseconds: 50));
      }
      if (!mounted) return;
      final args = await platform.invokeMethod('checkPendingNavigation');
      if (args == null || args is! Map) {
        if (kDebugMode) {
          debugPrint(
            '[Main][StartupTrace:$traceToken] checkPendingNavigation($source): no pending payload',
          );
        }
        return;
      }
      final navArgs = Map<String, dynamic>.from(args);
      final navTraceToken = _activeStartupTraceToken(navArgs);
      if (kDebugMode) {
        debugPrint(
          '[Main][StartupTrace:$navTraceToken] checkPendingNavigation($source) payload: $navArgs',
        );
      }
      _schedulePendingNavigation(navArgs, attempt: 0);
    } catch (e) {
      if (e is MissingPluginException) {
        return; // channel not implemented on this platform
      }
      ErrorHandler.logError(
        '[Main][StartupTrace:${_activeStartupTraceToken()}] Error checking pending navigation ($source): $e',
        error: e,
      );
    } finally {
      _isCheckingPendingNavigation = false;
    }
  }

  bool _isDuplicateNavigation(Map<String, dynamic> args, String traceToken) {
    final token = args['startupTraceToken']?.toString();
    if (token == null || token.isEmpty) return false;
    if (_handledNavigationTraceTokens.contains(token)) {
      if (kDebugMode) {
        debugPrint(
          '[Main][StartupTrace:$traceToken] Duplicate navigation ignored for token=$token',
        );
      }
      return true;
    }
    _handledNavigationTraceTokens.add(token);
    if (_handledNavigationTraceTokens.length > _kHandledTraceTokenCacheLimit) {
      _handledNavigationTraceTokens.remove(_handledNavigationTraceTokens.first);
    }
    return false;
  }

  void _schedulePendingNavigation(
    Map<String, dynamic> navArgs, {
    required int attempt,
  }) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = _navigatorKey.currentState;
      if (navigator != null) {
        _handleNavigation(navArgs);
        return;
      }
      if (attempt < _kPendingNavMaxRetries) {
        Future.delayed(_kPendingNavRetryDelay, () {
          if (mounted) {
            _schedulePendingNavigation(navArgs, attempt: attempt + 1);
          }
        });
      } else if (kDebugMode) {
        debugPrint(
          '[Main] Pending navigation dropped: navigator not ready after $_kPendingNavMaxRetries retries',
        );
      }
    });
  }

  Future<void> _checkPendingInterrupt() async {
    try {
      final hasPending = await platform.invokeMethod<bool>(
        'checkPendingInterrupt',
      );
      if (hasPending == true && mounted) {
        await Future.delayed(const Duration(milliseconds: 80));
        if (!mounted) return;
        await platform.invokeMethod('triggerInterruptionOverlay');
      }
    } catch (e) {
      if (e is MissingPluginException) {
        return; // channel not implemented on this platform
      }
      ErrorHandler.logError(
        '[Main] Error checking pending interrupt: $e',
        error: e,
      );
    }
  }

  /// Normalize nav args from iOS userInfo (NSNumber -> int for surahId/ayahNum/adhkarId)
  Map<String, dynamic> _normalizeContentNotificationNavArgs(
    Map<String, dynamic> args,
  ) {
    final out = Map<String, dynamic>.from(args);
    final s = args['surahId'];
    if (s != null) out['surahId'] = s is int ? s : (s as num).toInt();
    final a = args['ayahNum'];
    if (a != null) out['ayahNum'] = a is int ? a : (a as num).toInt();
    final e = args['adhkarId'];
    if (e != null) out['adhkarId'] = e is int ? e : (e as num).toInt();
    // Ensure contentType present (OverlayNavigationHandler expects it)
    if (!out.containsKey('contentType') && out['type'] != null) {
      out['contentType'] = out['type'];
    }
    return out;
  }

  Future<void> _handleNavigation(Map<String, dynamic> args) async {
    final traceToken = _activeStartupTraceToken(args);
    if (_isDuplicateNavigation(args, traceToken)) {
      return;
    }
    if (kDebugMode) {
      debugPrint('[Main][StartupTrace:$traceToken] Handling navigation: $args');
    }

    if ((args['contentType'] as String?) == 'home') {
      await _resetToLauncherRoot(
        reason: 'launcher_home_event',
        traceToken: traceToken,
        forceHome: false,
      );
      return;
    }

    if (!mounted) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) {
      _schedulePendingNavigation(args, attempt: 0);
      return;
    }

    // Immediately clear any stale routes so the previous session's screen is
    // not visible during the async DB query inside OverlayNavigationHandler.
    navigator.popUntil((route) => route.isFirst);

    await OverlayNavigationHandler.handleNavigation(
      args,
      navigator: navigator,
      contextForSnackBar: _navigatorKey.currentContext,
    );

    // Overlay tap signals the user is about to read the chunk — mark it as read
    // so the home card and native progress advance immediately.
    if (args['markAsRead'] == true &&
        (args['contentType'] as String?) == 'quran') {
      final rawEndSurah = args['endSurahNum'] as int?;
      final rawEndAyah = args['endAyahNum'] as int?;
      final endSurah = (rawEndSurah != null && rawEndSurah > 0)
          ? rawEndSurah
          : (args['surahId'] as int?);
      final endAyah = (rawEndAyah != null && rawEndAyah > 0)
          ? rawEndAyah
          : (args['ayahNum'] as int?);
      if (endSurah != null && endSurah > 0 && endAyah != null && endAyah > 0) {
        await StorageService.setLastReadFromVerse(
          surah: endSurah,
          ayah: endAyah,
        );
        if (kDebugMode) {
          debugPrint('[Main] overlay tap → marked as read: $endSurah:$endAyah');
        }
      }
      ref.invalidate(lastReadCardProvider);
    }
  }

  PageRoute<void> _buildInstantRoute(Widget child) {
    return PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => child,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }

  Future<void> _resetToLauncherRoot({
    required String reason,
    required String traceToken,
    bool forceHome = false,
    int attempt = 0,
  }) async {
    if (!mounted) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) {
      if (attempt < _kLauncherResetMaxRetries) {
        if (kDebugMode) {
          debugPrint(
            '[Main][StartupTrace:$traceToken] Launcher reset deferred ($reason): navigator null (attempt ${attempt + 1}/$_kLauncherResetMaxRetries)',
          );
        }
        Future.delayed(_kLauncherResetRetryDelay, () {
          if (mounted) {
            _resetToLauncherRoot(
              reason: reason,
              traceToken: traceToken,
              forceHome: forceHome,
              attempt: attempt + 1,
            );
          }
        });
      } else if (kDebugMode) {
        debugPrint(
          '[Main][StartupTrace:$traceToken] Launcher reset dropped ($reason): navigator null after $_kLauncherResetMaxRetries retries',
        );
      }
      return;
    }

    final onboardingComplete = forceHome
        ? true
        : await _safeReadOnboardingComplete(traceToken);
    final useHome = forceHome || onboardingComplete;
    final Widget root = useHome
        ? const HomeScreen()
        : OnboardingScreen(
            key: ValueKey<int>(DateTime.now().microsecondsSinceEpoch),
          );

    await navigator.pushAndRemoveUntil(_buildInstantRoute(root), (_) => false);

    if (kDebugMode) {
      debugPrint(
        '[Main][StartupTrace:$traceToken] Launcher reset ($reason) -> ${useHome ? 'home' : 'onboarding'} (forceHome=$forceHome, onboardingComplete=$onboardingComplete, onboardingCheckSkipped=$forceHome)',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<({String theme, String? appLanguage})>(
      valueListenable: StorageService.themeLocaleNotifier,
      builder: (context, themeLocale, _) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          navigatorObservers: [appRouteObserver],
          // App configuration
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,

          // Theme configuration
          theme: AppThemes.lightTheme,
          darkTheme: AppThemes.darkTheme,
          themeMode: themeLocale.theme == 'dark'
              ? ThemeMode.dark
              : themeLocale.theme == 'light'
              ? ThemeMode.light
              : ThemeMode.system,
          // Localization - follow settings
          locale: themeLocale.appLanguage != null
              ? Locale(themeLocale.appLanguage!)
              : null,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,

          routes: {
            '/intervention_overlay': (context) =>
                const InterventionOverlayScreen(),
          },

          // Without this, a pushNamed for a route that isn't registered (a stale
          // notification payload or a native deep link naming an old route) hits
          // WidgetsApp's default handler and crashes with "Null check operator
          // used on a null value". Fall back to home and report instead.
          onUnknownRoute: (settings) {
            ErrorHandler.logError(
              'Unknown route requested: ${settings.name}',
              error: 'unknown_route',
            );
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (context) => const HomeScreen(),
            );
          },

          // Navigate based on onboarding status
          home: widget.showOnboarding
              ? const OnboardingScreen()
              : const HomeScreen(),
        );
      },
    );
  }
}
