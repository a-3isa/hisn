// lib/main.dart
// Hesn (حصن) - Your Spiritual Fortress
// Main entry point for the application

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';

import 'package:hive_flutter/hive_flutter.dart';

import 'utils/constants.dart';
import 'utils/themes.dart';
import 'utils/performance_logger.dart';
import 'services/services.dart';
import 'services/database_service.dart';
import 'services/content_scheduler.dart';
import 'models/app_settings.dart';
import 'models/content_item.dart';

import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/intervention_overlay_screen.dart';
import 'screens/surah_detail_screen.dart';
import 'screens/adhkar_detail_screen.dart';

/// Entrypoint for intervention overlay
@pragma('vm:entry-point')
void interventionMain() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Hive for the intervention overlay
  // This is needed because this runs in a separate entrypoint from main()
  try {
    await Hive.initFlutter();

    // Register adapters
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(ContentItemAdapter());
    }

    if (kDebugMode) {
      print('[interventionMain] Hive initialized successfully');
    }
  } catch (e) {
    if (kDebugMode) {
      print('[interventionMain] Error initializing Hive: $e');
    }
  }

  // Initialize StorageService for pre-cached content access
  try {
    // StorageService.init() handles necessary Hive box opening
    await StorageService.init();
    if (kDebugMode) {
      print('[interventionMain] StorageService initialized');
    }
  } catch (e) {
    if (kDebugMode) {
      print('[interventionMain] StorageService init error: $e');
    }
  }

  runApp(const InterventionApp());
}

class InterventionApp extends StatelessWidget {
  const InterventionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hisn Intervention',
      theme: AppThemes.darkTheme,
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

/// Main entry point for the Hesn app
void main() async {
  // Ensure Flutter binding is initialized
  WidgetsFlutterBinding.ensureInitialized();

  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppConstants.backgroundDark,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize Hive for local storage
  await Hive.initFlutter();

  // Register Hive adapters
  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(ContentItemAdapter());
  }

  // Check if this is an overlay launch
  bool isOverlay = await _checkIfOverlay();
  if (kDebugMode) {
    print('[Main] Is overlay launch: $isOverlay');
  }

  if (isOverlay) {
    runApp(const OverlayApp());
  } else {
    // CRITICAL: Initialize StorageService before app runs
    // This allows us to check onboarding status and load settings immediately
    try {
      await StorageService.init();
    } catch (e) {
      if (kDebugMode) print('[Main] Critical StorageService init failed: $e');
    }

    runApp(const HesnAppLoader());
  }
}

/// Check if this is an overlay launch by trying to get blocked package
/// Retries multiple times to handle method channel initialization race condition
Future<bool> _checkIfOverlay() async {
  const channel = MethodChannel('com.example.hisn/overlay');

  // Retry up to 2 times with short timeout (optimized from 5 retries)
  for (int attempt = 0; attempt < 2; attempt++) {
    try {
      final blockedPackage = await channel
          .invokeMethod('getBlockedPackage')
          .timeout(const Duration(milliseconds: 200), onTimeout: () => null);

      if (kDebugMode) {
        print(
          '[Main] Attempt ${attempt + 1}: Blocked package: $blockedPackage',
        );
      }

      if (blockedPackage != null && blockedPackage.toString().isNotEmpty) {
        return true;
      }
    } catch (e) {
      if (kDebugMode) {
        print('[Main] Attempt ${attempt + 1}: Error checking overlay: $e');
      }
      // Continue to next attempt on error
    }
  }

  if (kDebugMode) {
    print('[Main] Not an overlay launch after all attempts');
  }
  return false;
}

/// Lightweight overlay app for intervention screen
class OverlayApp extends StatelessWidget {
  const OverlayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hisn Overlay',
      theme: AppThemes.darkTheme,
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
  // We can determine this immediately since StorageService is already init in main()
  late final bool _showOnboarding;

  @override
  void initState() {
    super.initState();
    _showOnboarding = !StorageService.isOnboardingComplete();
    _initializeBackgroundServices();
  }

  Future<void> _initializeBackgroundServices() async {
    final perfLogger = PerformanceLogger();
    perfLogger.startPhase('Background Init');

    try {
      // Initialize Database (needed for content)
      await DatabaseService().initialize();

      // Load Content
      final initializer = ContentInitializer();
      await initializer.loadLocalContent();

      // Load settings and blocked apps
      final settings = StorageService.loadSettings();
      final blockedApps = StorageService.loadBlockedApps();

      // Initialize dependent services
      await Future.wait([
        Future(
          () => FrequencyManager().initialize(
            settings.interruptionIntervalMinutes,
          ),
        ),
        AppMonitorService().initialize(blockedApps),
      ]);

      perfLogger.endPhase('Background Init');

      // Post-init tasks
      if (mounted) {
        // Ensure content is scheduled for overlays
        await ContentScheduler().ensureContentScheduled();

        // Start monitoring if there are blocked apps
        if (blockedApps.isNotEmpty) {
          await AppMonitorService().startMonitoring();
        }
      }

      if (kDebugMode) {
        print('[Main] Background services initialized successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        print('[Main] Background init error: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show App IMMEDIATELY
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

class _HesnAppState extends State<HesnApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  static const platform = MethodChannel('com.hesn.app/monitor');

  @override
  void initState() {
    super.initState();
    _setupMethodChannel();
  }

  void _setupMethodChannel() {
    // Register callback with AppMonitorService which manages the MethodChannel
    AppMonitorService().onNavigationRequested = (args) {
      _handleNavigation(args);
    };

    // Note: We don't set a separate handler here because AppMonitorService
    // already sets one for the 'com.hesn.app/monitor' channel.
    // Setting another one would overwrite it (or be overwritten).

    // Check for pending navigation (Cold Start)
    _checkPendingNavigation();
  }

  Future<void> _checkPendingNavigation() async {
    try {
      // Small delay to ensure DB is initialized if cold start
      // Although DatabaseService().initialize() is waited in HesnAppLoader,
      // extra safety doesn't hurt.
      final args = await platform.invokeMethod('checkPendingNavigation');
      if (args != null && args is Map) {
        if (kDebugMode) {
          print('[Main] Found pending navigation args: $args');
        }
        final navArgs = Map<String, dynamic>.from(args);
        // Wait a bit for the navigator to be surely ready if needed,
        // though 'home' is synchronous.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _handleNavigation(navArgs);
        });
      }
    } catch (e) {
      if (kDebugMode) {
        print('[Main] Error checking pending navigation: $e');
      }
    }
  }

  void _handleNavigation(Map<String, dynamic> args) async {
    // Show debug info
    if (kDebugMode) {
      print('[Main] Handling navigation: $args');
    }

    // Add delay to ensure UI is stable (fix for "just the app" issue)
    await Future.delayed(const Duration(milliseconds: 500));

    // Ensure we are in a valid state to push
    if (!mounted) return;

    final contentType = args['contentType'] as String?;

    // Safety check - if navigator not ready
    if (_navigatorKey.currentState == null) {
      if (kDebugMode) print('[Main] Navigator state is null, cannot navigate');
      return;
    }

    if (contentType == 'quran') {
      final surahId = args['surahId'] as int?;
      final ayahNum = args['ayahNum'] as int?;

      if (surahId != null && surahId > 0) {
        try {
          // Get reliable SurahInfo
          final surahInfo = await DatabaseService().getSurahInfo(surahId);

          if (surahInfo != null) {
            // Calculate target page for specific ayah if provided
            int? targetPage;
            if (ayahNum != null && ayahNum > 0) {
              targetPage = await DatabaseService().getPageForAyah(
                surahId,
                ayahNum,
              );
            }

            if (kDebugMode) {
              print('Navigating to Quran: Surah $surahId, Page $targetPage');
            }

            _navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (context) => SurahDetailScreen(
                  surah: surahInfo,
                  // If target page found, override surah.startPage
                  initialPage: targetPage,
                  initialAyah: ayahNum,
                  highlightAyah: ayahNum,
                ),
              ),
            );
          } else {
            if (kDebugMode) print('Could not find SurahInfo for id $surahId');
            if (_navigatorKey.currentContext != null) {
              ScaffoldMessenger.of(_navigatorKey.currentContext!).showSnackBar(
                SnackBar(content: Text('Error: Surah $surahId not found')),
              );
            }
          }
        } catch (e) {
          if (kDebugMode) print('Navigation error: $e');
        }
      }
    } else if (contentType == 'supplication' ||
        contentType == 'adhkar' ||
        contentType == 'hisn') {
      // Check for 'hisn' and 'adhkar' too
      final categoryName = args['categoryName'] as String?;
      if (categoryName != null) {
        try {
          if (kDebugMode) print('Searching for category: $categoryName');

          final category = await DatabaseService().getCategoryByName(
            categoryName,
          );

          if (category != null && _navigatorKey.currentState != null) {
            _navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (context) => AdhkarDetailScreen(category: category),
              ),
            );
          } else {
            if (kDebugMode) print('Category not found: $categoryName');
            if (_navigatorKey.currentContext != null) {
              ScaffoldMessenger.of(_navigatorKey.currentContext!).showSnackBar(
                SnackBar(
                  content: Text('Category "$categoryName" not found'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        } catch (e) {
          if (kDebugMode) print('Navigation error: $e');
        }
      } else {
        if (_navigatorKey.currentContext != null) {
          ScaffoldMessenger.of(_navigatorKey.currentContext!).showSnackBar(
            const SnackBar(
              content: Text('Error: No category name provided'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } else {
      // Unknown content type
      if (kDebugMode) print('Unknown content type: $contentType');
      if (_navigatorKey.currentContext != null) {
        ScaffoldMessenger.of(_navigatorKey.currentContext!).showSnackBar(
          SnackBar(
            content: Text('Unknown content type: $contentType'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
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
          themeMode: ThemeMode.dark, // Default to dark theme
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
