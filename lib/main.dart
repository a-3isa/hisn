// lib/main.dart
// Hesn (حصن) - Your Spiritual Fortress
// Main entry point for the application

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:quran_library/quran.dart';
// Import required for dependency injection fix

// Get is used only for quran_library's AudioCtrl (InternetConnectionService).
// The app does not use Get for state management; this is dependency injection for the Quran package.
import 'package:get/get.dart';

import 'l10n/app_localizations.dart';

import 'package:hive_flutter/hive_flutter.dart';

import 'utils/constants.dart';
import 'utils/themes.dart';
import 'utils/error_handler.dart';
import 'utils/performance_logger.dart';
import 'services/services.dart';
import 'services/database_service.dart';
import 'services/content_scheduler.dart';
import 'models/app_settings.dart';
import 'models/content_item.dart';

import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/intervention_overlay_screen.dart';
import 'services/overlay_navigation_handler.dart';

/// Main entry point for the Hesn app
void main() async {
  // Ensure Flutter binding is initialized
  WidgetsFlutterBinding.ensureInitialized();
  await ErrorHandler.initialize();

  // Required by quran_library's AudioCtrl. Not used for app state management.
  Get.put(InternetConnectionService(), permanent: true);

  await QuranLibrary.init();

  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Enable Edge-to-Edge mode
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Set system UI overlay style - only set icon brightness, colors handled by Android
  // Note: On Android 15+, bar colors are controlled by enableEdgeToEdge() in MainActivity
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      // Icon brightness will adapt based on app theme or be set per screen
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize Hive for local storage
  try {
    await Hive.initFlutter();

    // Register Hive adapters
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(ContentItemAdapter());
    }
  } catch (e) {
    ErrorHandler.logError('Hive init failed', error: e);
    // Continue without Hive, app may still work with limited features
  }

  // Check if this is an overlay launch
  bool isOverlay = await _checkIfOverlay();
  if (kDebugMode) debugPrint('[Main] Is overlay launch: $isOverlay');

  if (isOverlay) {
    runApp(const OverlayApp());
  } else {
    // CRITICAL: Initialize StorageService before app runs
    try {
      await StorageService.init();
    } catch (e) {
      ErrorHandler.logError('StorageService init failed', error: e);
      // HesnAppLoader will show error UI and retry if init failed
    }
    runApp(const HesnAppLoader());
  }
}

/// Check if this is an overlay launch by trying to get blocked package.
/// Single attempt only (method channel may not be ready on cold start).
Future<bool> _checkIfOverlay() async {
  const channel = MethodChannel('com.ahmed.hisn/overlay');

  try {
    final blockedPackage = await channel
        .invokeMethod('getBlockedPackage')
        .timeout(const Duration(milliseconds: 50), onTimeout: () => null);

    if (kDebugMode) {
      debugPrint('[Main] Blocked package: $blockedPackage');
    }

    if (blockedPackage != null && blockedPackage.toString().isNotEmpty) {
      return true;
    }
  } catch (e) {
    // Ignore errors for speed
  }

  if (kDebugMode) debugPrint('[Main] Not an overlay launch');
  return false;
}

/// Lightweight overlay app for intervention screen
class OverlayApp extends StatelessWidget {
  const OverlayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hisn Overlay',
      theme: AppThemes.lightTheme,
      home: const InterventionOverlayScreen(),
      debugShowCheckedModeBanner: false,
      // Force Arabic locale for overlay
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}

/// Initial loader widget that handles background service initialization
/// Renders the main app IMMEDIATELY without waiting
class HesnAppLoader extends StatefulWidget {
  const HesnAppLoader({super.key});

  @override
  State<HesnAppLoader> createState() => _HesnAppLoaderState();
}

class _HesnAppLoaderState extends State<HesnAppLoader> {
  late final bool _showOnboarding;
  String? _initError;
  bool _isRetrying = false;

  @override
  void initState() {
    super.initState();
    _showOnboarding = !StorageService.isOnboardingComplete();
    _initializeBackgroundServices();
    StorageService.incrementAppLaunchCount();
  }

  Future<void> _initializeBackgroundServices() async {
    final perfLogger = PerformanceLogger();
    perfLogger.startPhase('Background Init');

    // Request vital permissions if missed (User Requirement)
    // try {
    //   if (await Permission.notification.isDenied) {
    //     await Permission.notification.request();
    //   }
    //   // Note: Location is needed for Prayer Times if not manually set
    //   if (await Permission.location.isDenied) {
    //     await Permission.location.request();
    //   }
    // } catch (e) {
    //   if (kDebugMode) print('[Main] Error requesting permissions: $e');
    // }

    try {
      // Load settings and blocked apps immediately
      final settings = StorageService.loadSettings();
      final blockedApps = StorageService.loadBlockedApps();

      ErrorHandler.logInfo(
        'Loaded ${blockedApps.length} blocked apps from storage',
      );

      // CRITICAL FIX: Initialize and Start Monitoring IMMEDIATELY
      // This ensures the service runs as the first thing when the home screen starts loading
      await AppMonitorService().initialize(blockedApps);

      if (blockedApps.isNotEmpty) {
        await AppMonitorService().startMonitoring();
      }

      // Initialize Database (needed for content)
      await DatabaseService().initialize();

      // Parallelize remaining initialization
      await Future.wait([
        // Content needs DB
        ContentInitializer().loadLocalContent(),

        // Settings/Frequency
        Future(
          () => FrequencyManager().initialize(
            settings.interruptionIntervalMinutes,
          ),
        ),

        // Adhkar needs DB
        AdhkarService().initialize(),
      ]);

      // CRITICAL FIX: Explicitly ensure settings are synced to native
      // This fixes the race condition where native service starts before SharedPreferences is written
      await StorageService.saveSettings(settings);

      perfLogger.endPhase('Background Init');

      // Post-init tasks
      if (mounted) {
        // OPTIMIZATION: Defer content scheduling to after first frame
        // This allows the UI to render immediately
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          // Ensure content is scheduled for overlays
          await ContentScheduler().scheduleNextContent();

          // Monitoring is already started above!
        });
      }

      if (mounted) setState(() => _initError = null);
      ErrorHandler.logInfo('Background services initialized successfully');
    } catch (e, st) {
      ErrorHandler.logError('Background init failed', error: e, stackTrace: st);
      if (mounted) setState(() => _initError = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_initError != null && !_isRetrying) {
      return MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.orange),
                  const SizedBox(height: 16),
                  Text(
                    'Something went wrong',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _initError!,
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () async {
                      setState(() => _isRetrying = true);
                      await _initializeBackgroundServices();
                      if (mounted) setState(() => _isRetrying = false);
                    },
                    icon: _isRetrying
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                    label: Text(_isRetrying ? 'Retrying...' : 'Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return HesnApp(showOnboarding: _showOnboarding);
  }
}

/// Root widget for the Hesn application
class HesnApp extends StatefulWidget {
  final bool showOnboarding;

  const HesnApp({super.key, this.showOnboarding = false});

  @override
  State<HesnApp> createState() => _HesnAppState();
}

class _HesnAppState extends State<HesnApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  static const platform = MethodChannel('com.hesn.app/monitor');
  static const _contentNotificationChannel =
      MethodChannel('com.hesn.app/content_notification');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupMethodChannel();
    _setupContentNotificationChannel();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (Platform.isIOS) _scheduleContentNotificationIfEligible();
    }
  }

  void _setupContentNotificationChannel() {
    _contentNotificationChannel.setMethodCallHandler((call) async {
      if (call.method == 'contentNotificationDismissed') {
        await ContentScheduler().scheduleNextContent(force: true);
        await StorageService.setLastContentNotificationDismissTime(
            DateTime.now().millisecondsSinceEpoch);
        await StorageService.setContentNotificationShowing(false);
        if (kDebugMode) {
          debugPrint('[Main] Content notification dismissed (iOS tap); progress advanced');
        }
      }
      return null;
    });
  }

  Future<void> _scheduleContentNotificationIfEligible() async {
    try {
      final settings = StorageService.loadSettings();
      final intervalMinutes = settings.contentNotificationIntervalMinutes;
      if (intervalMinutes <= 0) return;
      if (StorageService.getContentNotificationShowing()) return;
      final lastDismiss = StorageService.getLastContentNotificationDismissTime();
      final now = DateTime.now().millisecondsSinceEpoch;
      if (lastDismiss > 0 &&
          now - lastDismiss < intervalMinutes * 60 * 1000) return;
      var content = StorageService.getNextScheduledContent();
      if (content == null) {
        await ContentScheduler().scheduleNextContent();
        content = StorageService.getNextScheduledContent();
      }
      if (content == null) return;
      final title = 'حِصْن المُسلم';
      var body = content.arabic ?? '';
      final ref = content.reference ?? '';
      if (ref.isNotEmpty) body += '\n$ref';
      var delaySeconds = (lastDismiss + intervalMinutes * 60 * 1000 - now) / 1000;
      if (delaySeconds < 1) delaySeconds = 1;
      await _contentNotificationChannel.invokeMethod('scheduleContentNotification', {
        'title': title,
        'body': body,
        'delaySeconds': delaySeconds.round(),
      });
      await StorageService.setContentNotificationShowing(true);
      if (kDebugMode) {
        debugPrint('[Main] Scheduled content notification (iOS) in ${delaySeconds.round()}s');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[Main] Content notification schedule error: $e');
      }
    }
  }

  void _setupMethodChannel() {
    // Register callback with AppMonitorService which manages the MethodChannel
    AppMonitorService().onNavigationRequested = (args) {
      _handleNavigation(args);
    };

    // Note: We don't set a separate handler here because AppMonitorService
    // already sets one for the 'com.hesn.app/monitor' channel.
    // Setting another one would overwrite it (or be overwritten).

    // Check for pending navigation (cold start from overlay "Keep Reading")
    _checkPendingNavigation();
    // Check for pending INTERRUPT (cold start) and show overlay if needed
    _checkPendingInterrupt();
  }

  static const int _kPendingNavMaxRetries = 5;
  static const Duration _kPendingNavRetryDelay = Duration(milliseconds: 50);

  Future<void> _checkPendingNavigation() async {
    try {
      // Short delay so first frame is scheduled and navigator key is attached (cold start).
      await Future.delayed(const Duration(milliseconds: 50));
      if (!mounted) return;
      final args = await platform.invokeMethod('checkPendingNavigation');
      if (args == null || args is! Map) return;
      if (kDebugMode) debugPrint('[Main] Found pending navigation args: $args');
      final navArgs = Map<String, dynamic>.from(args);
      _schedulePendingNavigation(navArgs, attempt: 0);
    } catch (e) {
      if (kDebugMode) debugPrint('[Main] Error checking pending navigation: $e');
    }
  }

  void _schedulePendingNavigation(Map<String, dynamic> navArgs, {required int attempt}) {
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
          if (mounted) _schedulePendingNavigation(navArgs, attempt: attempt + 1);
        });
      } else if (kDebugMode) {
        debugPrint('[Main] Pending navigation dropped: navigator not ready after $_kPendingNavMaxRetries retries');
      }
    });
  }

  Future<void> _checkPendingInterrupt() async {
    try {
      final hasPending = await platform.invokeMethod<bool>('checkPendingInterrupt');
      if (hasPending == true && mounted) {
        await Future.delayed(const Duration(milliseconds: 80));
        if (!mounted) return;
        await platform.invokeMethod('triggerInterruptionOverlay');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[Main] Error checking pending interrupt: $e');
    }
  }

  Future<void> _handleNavigation(Map<String, dynamic> args) async {
    if (kDebugMode) debugPrint('[Main] Handling navigation: $args');
    await Future.delayed(const Duration(milliseconds: 50));
    if (!mounted) return;
    await OverlayNavigationHandler.handleNavigation(
      args,
      navigator: _navigatorKey.currentState,
      contextForSnackBar: _navigatorKey.currentContext,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: StorageService.settingsNotifier,
      builder: (context, settings, _) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          // App configuration
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,

          // Theme configuration
          theme: AppThemes.lightTheme,
          darkTheme: AppThemes.darkTheme,
          themeMode: settings.theme == 'dark'
              ? ThemeMode.dark
              : settings.theme == 'light'
              ? ThemeMode.light
              : ThemeMode.system,
          // Localization - follow settings
          locale: settings.appLanguage != null
              ? Locale(settings.appLanguage!)
              : null,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,

          // Navigate based on onboarding status
          home: widget.showOnboarding
              ? const OnboardingScreen()
              : const HomeScreen(),
        );
      },
    );
  }
}
