// lib/main.dart
// Hesn (حصن) - Your Spiritual Fortress
// Main entry point for the application

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:quran_library/quran.dart';
// Import required for dependency injection fix

import 'package:get/get.dart'; // Explicitly import Get just in case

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
import 'models/adhkar_category.dart';

import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/intervention_overlay_screen.dart';
import 'screens/surah_detail_screen.dart';
import 'screens/adhkar_detail_screen.dart';
import 'screens/surah_screen_new.dart';

/// Main entry point for the Hesn app
void main() async {
  // Ensure Flutter binding is initialized
  WidgetsFlutterBinding.ensureInitialized();

  // FIX: Inject InternetConnectionService required by QuranLibrary's AudioCtrl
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
    if (kDebugMode) print('[Main] Hive init failed: $e');
    // Continue without Hive, app may still work with limited features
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
      // Ideally show a fatal error screen here or fallback to defaults
    }

    runApp(const HesnAppLoader());
  }
}

/// Check if this is an overlay launch by trying to get blocked package
/// Retries multiple times to handle method channel initialization race condition
Future<bool> _checkIfOverlay() async {
  const channel = MethodChannel('com.ahmed.hisn/overlay');

  // Retry up to 2 times with very short timeout
  for (int attempt = 0; attempt < 1; attempt++) {
    try {
      final blockedPackage = await channel
          .invokeMethod('getBlockedPackage')
          .timeout(const Duration(milliseconds: 50), onTimeout: () => null);

      if (kDebugMode) {
        print(
          '[Main] Attempt ${attempt + 1}: Blocked package: $blockedPackage',
        );
      }

      if (blockedPackage != null && blockedPackage.toString().isNotEmpty) {
        return true;
      }
    } catch (e) {
      // Ignore errors for speed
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
  // We can determine this immediately since StorageService is already init in main()
  late final bool _showOnboarding;

  @override
  void initState() {
    super.initState();
    _showOnboarding = !StorageService.isOnboardingComplete();
    _initializeBackgroundServices();

    // Increment launch count for delayed permission requests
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

      if (kDebugMode) {
        print('[Main] Loaded ${blockedApps.length} blocked apps from storage');
        for (var app in blockedApps) {
          print(
            '[Main]   - ${app.appName}: ${app.packageName} (enabled=${app.isEnabled})',
          );
        }
      }

      // CRITICAL FIX: Initialize and Start Monitoring IMMEDIATELY
      // This ensures the service runs as the first thing when the home screen starts loading
      await AppMonitorService().initialize(blockedApps);

      if (blockedApps.isNotEmpty) {
        if (kDebugMode) {
          print('[Main] Starting monitoring service immediately...');
        }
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
      if (kDebugMode) {
        print('[Main] ✓ Settings explicitly synced to native');
      }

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

  Future<void> _handleNavigation(Map<String, dynamic> args) async {
    // Show debug info
    if (kDebugMode) {
      print('[Main] Handling navigation: $args');
    }

    // Add delay to ensure UI is stable (fix for "just the app" issue)
    await Future.delayed(const Duration(milliseconds: 100));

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
            // Calculate target page for specific ayah if provided
            int targetPage = surahInfo.startPage;
            int? ayahUniqueId;

            if (ayahNum != null && ayahNum > 0) {
              final verse = await DatabaseService().getAyah(surahId, ayahNum);
              if (verse != null) {
                targetPage = verse.page;
                ayahUniqueId = verse.id;
              }
            }

            'Navigating to Quran: Surah $surahId, Page $targetPage, UQ $ayahUniqueId';

            if (ayahUniqueId != null) {
              await _navigatorKey.currentState?.push(
                PageRouteBuilder(
                  pageBuilder: (context, animation, secondaryAnimation) =>
                      SurahScreen(
                        pageNumber: targetPage,
                        ayahUQNum: ayahUniqueId! + 1,
                      ),
                  transitionDuration: Duration.zero,
                  reverseTransitionDuration: Duration.zero,
                ),
              );
            } else {
              await _navigatorKey.currentState?.push(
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
            }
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
      final adhkarId = args['adhkarId'] as int?;

      if (kDebugMode) {
        print(
          'Azkar navigation: adhkarId=$adhkarId, categoryName=$categoryName',
        );
      }

      try {
        AdhkarCategory? category;

        // Try to get category by adhkarId first (more precise)
        if (adhkarId != null && adhkarId > 0) {
          category = await DatabaseService().getCategoryForAdhkar(adhkarId);
          if (kDebugMode) {
            print('Found category by adhkarId: ${category?.nameAr}');
          }
        }

        // Fallback to category name lookup
        if (category == null && categoryName != null) {
          if (kDebugMode) {
            print('Falling back to category name lookup: $categoryName');
          }
          category = await DatabaseService().getCategoryByName(categoryName);
        }

        if (category != null && _navigatorKey.currentState != null) {
          await _navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (context) => AdhkarDetailScreen(category: category!),
            ),
          );
        } else {
          if (kDebugMode) print('Category not found');
          if (_navigatorKey.currentContext != null) {
            ScaffoldMessenger.of(_navigatorKey.currentContext!).showSnackBar(
              const SnackBar(
                content: Text('Category not found'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      } catch (e) {
        if (kDebugMode) print('Navigation error: $e');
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
