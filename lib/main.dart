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
import 'services/services.dart';
import 'services/content_scheduler.dart';
import 'models/content_item.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/intervention_overlay_screen.dart';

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

    if (kDebugMode) print('[interventionMain] Hive initialized successfully');
  } catch (e) {
    if (kDebugMode) print('[interventionMain] Error initializing Hive: $e');
  }

  // Initialize StorageService for pre-cached content access
  try {
    await StorageService.init();
    if (kDebugMode) {
      print(
        '[interventionMain] StorageService initialized for pre-cached content',
      );
    }
  } catch (e) {
    if (kDebugMode)
      print('[interventionMain] StorageService init error (falling back): $e');
  }

  runApp(const InterventionApp());
}

class InterventionApp extends StatelessWidget {
  const InterventionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hesn Intervention',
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

  // Initialize Hive for local storage (needed for both main app and overlay)
  await Hive.initFlutter();

  // Register Hive adapters
  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(ContentItemAdapter());
  }

  // Check if this is an overlay launch
  bool isOverlay = await _checkIfOverlay();
  if (kDebugMode) print('[Main] Is overlay launch: $isOverlay');

  if (isOverlay) {
    // Run the overlay app (lightweight, but needs Hive for content)
    runApp(const OverlayApp());
  } else {
    // Run the full app with all initializations

    // Open Hive boxes (settings and stats boxes)
    // Note: Content box is opened by ContentManager/StorageService on demand
    await Hive.openBox(AppConstants.hiveSettingsBox);
    await Hive.openBox(AppConstants.hiveStatsBox);

    // Run the app with error handling
    runApp(const HesnAppLoader());
  }
}

/// Check if this is an overlay launch by trying to get blocked package
/// Retries multiple times to handle method channel initialization race condition
Future<bool> _checkIfOverlay() async {
  const channel = MethodChannel('com.example.hisn/overlay');

  // Retry up to 5 times with increasing delays
  for (int attempt = 0; attempt < 5; attempt++) {
    try {
      // Small delay to allow native method channel to be set up
      if (attempt > 0) {
        await Future.delayed(Duration(milliseconds: 100 * attempt));
      }

      final blockedPackage = await channel
          .invokeMethod('getBlockedPackage')
          .timeout(const Duration(milliseconds: 500), onTimeout: () => null);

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

  if (kDebugMode) print('[Main] Not an overlay launch after all attempts');
  return false;
}

/// Lightweight overlay app for intervention screen
class OverlayApp extends StatelessWidget {
  const OverlayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hesn Overlay',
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

/// Initial loader widget that handles service initialization
class HesnAppLoader extends StatefulWidget {
  const HesnAppLoader({super.key});

  @override
  State<HesnAppLoader> createState() => _HesnAppLoaderState();
}

class _HesnAppLoaderState extends State<HesnAppLoader> {
  bool _isInitialized = false;
  bool _onboardingComplete = false;
  String _loadingStatus = 'Initializing...';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  Future<void> _initializeServices() async {
    try {
      // Phase 1: Initialize storage (must be first)
      setState(() => _loadingStatus = 'Loading storage...');
      await StorageService.init();

      // Phase 2: Parallel initialization of independent services
      setState(() => _loadingStatus = 'Loading content...');

      final initializer = ContentInitializer();

      // Run these in parallel - they don't depend on each other
      await Future.wait([
        initializer.loadLocalContent(),
        ContentManager().initialize(),
      ]);

      // Phase 3: Load settings and initialize dependent services
      setState(() => _loadingStatus = 'Loading settings...');

      // Check onboarding status
      _onboardingComplete = StorageService.isOnboardingComplete();

      final settings = StorageService.loadSettings();
      final blockedApps = StorageService.loadBlockedApps();

      // Initialize frequency manager and app monitor in parallel
      await Future.wait([
        Future(
          () => FrequencyManager().initialize(settings.dailyInterruptionLimit),
        ),
        AppMonitorService().initialize(blockedApps),
      ]);

      // Phase 4: Pre-schedule content for instant overlay display
      setState(() => _loadingStatus = 'Scheduling content...');
      await ContentScheduler().ensureContentScheduled(
        preferredTypes: settings.contentPreferences,
        useSmartTiming: settings.smartTiming,
      );

      setState(() {
        _isInitialized = true;
        _loadingStatus = 'Ready!';
      });

      if (kDebugMode) {
        print('[Main] All services initialized successfully');
        print('[Main] Onboarding complete: $_onboardingComplete');
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        print('[Main] Error during initialization: $e');
        print('[Main] Stack trace: $stackTrace');
      }
      setState(() {
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_errorMessage != null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppThemes.darkTheme,
        home: _ErrorScreen(
          message: _errorMessage!,
          onRetry: () {
            setState(() {
              _errorMessage = null;
              _loadingStatus = 'Retrying...';
            });
            _initializeServices();
          },
        ),
      );
    }

    if (!_isInitialized) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppThemes.darkTheme,
        home: _LoadingScreen(status: _loadingStatus),
      );
    }

    return HesnApp(showOnboarding: !_onboardingComplete);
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      // App configuration
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,

      // Theme configuration
      theme: AppThemes.lightTheme,
      darkTheme: AppThemes.darkTheme,
      themeMode: ThemeMode.dark, // Default to dark theme
      // Localization - follow system language
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,

      // Navigate based on onboarding status
      home: widget.showOnboarding
          ? const OnboardingScreen()
          : const HomeScreen(),
    );
  }
}

/// Loading screen shown while services initialize
class _LoadingScreen extends StatelessWidget {
  final String status;

  const _LoadingScreen({required this.status});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App icon
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: AppConstants.primaryGreen.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: AppConstants.primaryGreen, width: 2),
              ),
              child: const Icon(
                Icons.shield_rounded,
                size: 60,
                color: AppConstants.primaryGreen,
              ),
            ),

            const SizedBox(height: 32),

            // App name
            const Text(
              'HESN',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 40,
                fontWeight: FontWeight.w300,
                letterSpacing: 8,
                color: AppConstants.textPrimary,
              ),
            ),

            const SizedBox(height: 8),

            // Arabic name
            Text(
              AppConstants.appNameArabic,
              style: AppThemes.arabicMedium.copyWith(
                color: AppConstants.secondaryGold,
              ),
              textDirection: TextDirection.rtl,
            ),

            const SizedBox(height: 48),

            // Loading indicator
            SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppConstants.secondaryGold,
                ),
                backgroundColor: AppConstants.primaryGreen.withValues(
                  alpha: 0.2,
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Loading status
            Text(
              status,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: AppConstants.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Error screen shown when initialization fails
class _ErrorScreen extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorScreen({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Error icon
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppConstants.error.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  size: 40,
                  color: AppConstants.error,
                ),
              ),

              const SizedBox(height: 24),

              // Error title
              const Text(
                'Initialization Error',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppConstants.textPrimary,
                ),
              ),

              const SizedBox(height: 16),

              // Error message
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  color: AppConstants.textSecondary,
                ),
              ),

              const SizedBox(height: 32),

              // Retry button
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primaryGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
