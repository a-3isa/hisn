// lib/screens/onboarding_screen.dart
// Premium 4-screen onboarding flow for first-time users
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../l10n/generated/app_localizations.dart';
import '../utils/constants.dart';

import '../services/app_monitor_service.dart';
import '../services/analytics_service.dart';
import '../services/prayer_service.dart';
import '../services/prayer_service_helper.dart';
import '../services/estimated_location_service.dart';
import '../services/prayer_defaults_for_region.dart';
import '../services/storage_service.dart';
import '../models/prayer_time_settings.dart';
import 'app_selection_screen.dart';
import 'home_screen.dart';
import '../widgets/permission_explanation_dialog.dart';
import '../utils/error_handler.dart';
import '../services/permission_request_queue.dart';

/// OnboardingScreen shows a premium 5-page introduction to the app. (T051, T052)
/// T051: Feature overview (Quran, Adhkar, App Monitoring) + permission explanations.
/// T052: Permission request flow: notification, usage (Android), overlay (Android), location.
/// Automatically follows system language (English/Arabic).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.onStandardPermissionRequestStarted});

  @visibleForTesting
  final FutureOr<void> Function()? onStandardPermissionRequestStarted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Animation controllers
  late AnimationController _breathingController;
  late AnimationController _glowController;
  late AnimationController _orbController;
  late Animation<double> _breathingAnimation;
  late Animation<double> _glowAnimation;

  // Permission states
  // ignore: prefer_final_fields - These can't be easily checked from Flutter
  bool _overlayGranted = false;
  // ignore: prefer_final_fields - These can't be easily checked from Flutter
  bool _usageGranted = false;
  bool _notificationGranted = false;
  bool _locationGranted = false;
  bool _standardPermissionRequestInFlight = false;
  Timer? _permissionAutoRequestTimer;

  // Page-specific gradient colors (one per screen for visual variety)
  static const List<List<Color>> _pageGradients = [
    [Color(0xFF0D7C66), Color(0xFF1B4D3E)], // Green
    [Color(0xFF2E4057), Color(0xFF1B4D3E)], // Blue-green
    [Color(0xFF4A5568), Color(0xFF1B4D3E)], // Gray-green
    [Color(0xFF1B4D3E), Color(0xFF0D7C66)], // Dark green
    [Color(0xFF2E4057), Color(0xFF4A5568)], // Slate
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initAnimations();
    _checkPermissions();
    // Preload apps only when Family Controls build (for AppSelectionScreen)
    if (AppConstants.useFamilyControls) {
      AppMonitorService().preloadInstalledApps();
    }
  }

  void _initAnimations() {
    // Breathing animation for icon
    _breathingController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);

    _breathingAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _breathingController, curve: Curves.easeInOut),
    );

    // Glow animation
    _glowController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _glowAnimation = Tween<double>(begin: 0.3, end: 0.6).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    // Orb floating animation
    _orbController = AnimationController(
      duration: const Duration(seconds: 8),
      vsync: this,
    )..repeat();
  }

  Future<void> _checkPermissions() async {
    final notificationStatus = await Permission.notification.status;
    final locationStatus = await Permission.location.status;
    // Android-only: overlay and usage permissions; on iOS treat as granted
    bool overlayGranted = true;
    bool usageGranted = true;
    if (Platform.isAndroid) {
      overlayGranted = await AppMonitorService().canDrawOverlays();
      usageGranted = await AppMonitorService().hasUsageStatsPermission();
    }

    if (mounted) {
      setState(() {
        _notificationGranted = notificationStatus.isGranted;
        _locationGranted = locationStatus.isGranted;
        _overlayGranted = overlayGranted;
        _usageGranted = usageGranted;
      });
    }
  }

  Future<void> _requestStandardPermissions() async {
    if (_standardPermissionRequestInFlight) return;
    _standardPermissionRequestInFlight = true;
    try {
      await widget.onStandardPermissionRequestStarted?.call();
      if (!mounted) return;
      await _checkPermissions();
      if (!mounted) return;

      // Request Notification with explanation dialog
      if (!_notificationGranted) {
        await PermissionExplanationDialog.showNotification(context, () async {
          // iOS: defer request so system prompt isn't suppressed by dialog dismiss animation
          if (Platform.isIOS) {
            await Future.delayed(const Duration(milliseconds: 400));
          }
          if (!mounted) return;
          final status = await PermissionRequestQueue.request(
            Permission.notification,
          );
          if (!mounted) return;
          setState(() => _notificationGranted = status.isGranted);
        });
      }

      if (!mounted) return;

      // Brief pause between permission dialogs
      await Future.delayed(const Duration(milliseconds: 1000));
      if (!mounted) return;

      // Request Location with explanation dialog
      if (!_locationGranted) {
        await PermissionExplanationDialog.showLocation(context, () async {
          // iOS: defer request so system prompt isn't suppressed by dialog dismiss animation
          if (Platform.isIOS) {
            await Future.delayed(const Duration(milliseconds: 400));
          }
          if (!mounted) return;
          final status = await PermissionRequestQueue.request(
            Permission.location,
          );
          if (!mounted) return;
          setState(() => _locationGranted = status.isGranted);
          if (status.isGranted) {
            _syncLocationInBackground();
          }
        });
      }
    } finally {
      _standardPermissionRequestInFlight = false;
    }
  }

  /// Build pages with localized content (one concept per screen, UI/UX standard)
  List<_OnboardingPageData> _buildPages(AppLocalizations l10n) {
    return [
      _OnboardingPageData(
        icon: Icons.shield_rounded,
        headline: l10n.onboarding1Headline,
        body: l10n.onboarding1Body,
        gradientColors: _pageGradients[0],
      ),
      _OnboardingPageData(
        icon: Icons.touch_app_rounded,
        headline: l10n.onboarding2Headline,
        body: l10n.onboarding2Body,
        gradientColors: _pageGradients[1],
      ),
      _OnboardingPageData(
        icon: Icons.menu_book_rounded,
        headline: l10n.onboarding3Headline,
        body: l10n.onboarding3Body,
        gradientColors: _pageGradients[2],
      ),
      _OnboardingPageData(
        icon: Icons.mosque_rounded,
        headline: l10n.onboarding4Headline,
        body: l10n.onboarding4Body,
        gradientColors: _pageGradients[3],
      ),
      _OnboardingPageData(
        icon: Icons.security_rounded,
        headline: l10n.onboarding5Headline,
        body: l10n.onboarding5Body,
        gradientColors: _pageGradients[4],
        isPermissionPage: true,
      ),
    ];
  }

  void _nextPage(int totalPages) {
    if (_currentPage < totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _completeOnboarding() async {
    AnalyticsService().logOnboardingComplete();

    if (mounted) {
      final allPermissionsGranted = Platform.isAndroid
          ? (_overlayGranted &&
                _usageGranted &&
                _notificationGranted &&
                _locationGranted)
          : (_notificationGranted && _locationGranted);

      // Without Family Controls (iOS notification-only build), or if permissions missing, skip app selection and go home
      if (!AppConstants.useFamilyControls || !allPermissionsGranted) {
        unawaited(
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const HomeScreen()),
          ),
        );
        return;
      }
      await Navigator.of(context).push(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const AppSelectionScreen(isOnboarding: true),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(0.1, 0),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                child: child,
              ),
            );
          },
          transitionDuration: const Duration(milliseconds: 100),
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _permissionAutoRequestTimer?.cancel();
    _pageController.dispose();
    _breathingController.dispose();
    _glowController.dispose();
    _orbController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) {
      return const Scaffold(
        backgroundColor: AppConstants.backgroundDark,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    final pages = _buildPages(l10n);

    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      body: Stack(
        children: [
          // Animated background orbs
          ..._buildBackgroundOrbs(),

          // Main content
          SafeArea(
            child: Column(
              children: [
                // Page content with parallax
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: pages.length,
                    onPageChanged: (index) {
                      setState(() => _currentPage = index);
                      _permissionAutoRequestTimer?.cancel();
                      // Auto-request permissions when landing on the permission page
                      if (pages[index].isPermissionPage) {
                        // Small delay to let the page transition finish
                        _permissionAutoRequestTimer = Timer(
                          const Duration(milliseconds: 100),
                          () {
                            if (mounted) _requestStandardPermissions();
                          },
                        );
                      }
                    },
                    itemBuilder: (context, index) {
                      return AnimatedBuilder(
                        animation: _pageController,
                        builder: (context, child) {
                          double pageOffset = 0;
                          if (_pageController.position.haveDimensions) {
                            final page =
                                _pageController.page ?? index.toDouble();
                            pageOffset = page - index;
                          }
                          return _buildPage(pages[index], l10n, pageOffset);
                        },
                      );
                    },
                  ),
                ),

                // Premium page indicators
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: _buildPageIndicators(pages.length),
                ),

                // Navigation buttons
                _buildNavigationButtons(l10n, pages.length),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildBackgroundOrbs() {
    return [
      // Large primary orb
      AnimatedBuilder(
        animation: _orbController,
        builder: (context, child) {
          final progress = _orbController.value;
          return Positioned(
            top: 80 + math.sin(progress * 2 * math.pi) * 40,
            right: -60 + math.cos(progress * 2 * math.pi) * 30,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppConstants.primaryGreen.withValues(alpha: 0.15),
                    AppConstants.primaryGreen.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      // Secondary gold orb
      AnimatedBuilder(
        animation: _orbController,
        builder: (context, child) {
          final progress = _orbController.value;
          return Positioned(
            bottom: 200 + math.cos(progress * 2 * math.pi) * 25,
            left: -40 + math.sin(progress * 2 * math.pi) * 20,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppConstants.secondaryGold.withValues(alpha: 0.1),
                    AppConstants.secondaryGold.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ];
  }

  Widget _buildPage(
    _OnboardingPageData page,
    AppLocalizations l10n,
    double pageOffset,
  ) {
    // Parallax factors
    final iconOffset = pageOffset * 50;
    final textOffset = pageOffset * 100;

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Animated icon with glow rings
            Transform.translate(
              offset: Offset(iconOffset, 0),
              child: _buildAnimatedIcon(page),
            ),

            const SizedBox(height: 16),

            // Headline with gradient
            Transform.translate(
              offset: Offset(textOffset * 0.8, 0),
              child: ShaderMask(
                shaderCallback: (bounds) => LinearGradient(
                  colors: [
                    AppConstants.textPrimary,
                    AppConstants.textPrimary.withValues(alpha: 0.9),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ).createShader(bounds),
                child: Text(
                  page.headline,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                    letterSpacing: -0.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Body text
            Transform.translate(
              offset: Offset(textOffset, 0),
              child: Text(
                page.body,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  color: AppConstants.textSecondary.withValues(alpha: 0.9),
                  height: 1.6,
                ),
                textAlign: TextAlign.center,
              ),
            ),

            // Permission buttons (only on permission page, Android only for overlay/usage)
            if (page.isPermissionPage) ...[
              const SizedBox(height: 24),
              Transform.translate(
                offset: Offset(textOffset * 0.5, 0),
                child: RepaintBoundary(
                  child: PermissionButtons(
                    l10n: l10n,
                    overlayGranted: _overlayGranted,
                    usageGranted: _usageGranted,
                    onOverlayTap: Platform.isAndroid
                        ? () async {
                            await PermissionExplanationDialog.showOverlay(
                              context,
                              () async {
                                await AppMonitorService()
                                    .requestOverlayPermission();
                                if (!context.mounted) return;
                                // Status will be updated via didChangeAppLifecycleState
                              },
                            );
                          }
                        : () {},
                    onUsageTap: () => _requestUsageStatsPermission(),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Re-check permissions when returning from settings
      _checkPermissions();
    }
  }

  Widget _buildAnimatedIcon(_OnboardingPageData page) {
    return AnimatedBuilder(
      animation: Listenable.merge([_breathingAnimation, _glowAnimation]),
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            // Outer glow ring
            Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppConstants.primaryGreen.withValues(
                    alpha: _glowAnimation.value * 0.3,
                  ),
                  width: 1,
                ),
              ),
            ),
            // Middle glow ring
            Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppConstants.primaryGreen.withValues(
                    alpha: _glowAnimation.value * 0.5,
                  ),
                  width: 1.5,
                ),
              ),
            ),
            // Icon container with breathing animation
            Transform.scale(
              scale: _breathingAnimation.value,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppConstants.primaryGreen.withValues(alpha: 0.2),
                      AppConstants.primaryGreen.withValues(alpha: 0.1),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(35),
                  border: Border.all(
                    color: AppConstants.primaryGreen.withValues(alpha: 0.4),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppConstants.primaryGreen.withValues(
                        alpha: _glowAnimation.value,
                      ),
                      blurRadius: 40,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Icon(
                  page.icon,
                  size: 64,
                  color: AppConstants.primaryGreen,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _requestUsageStatsPermission() async {
    if (!Platform.isAndroid) return; // Usage stats is Android-only
    await PermissionExplanationDialog.showUsageStats(context, () async {
      const channel = MethodChannel('com.ahmed.app/monitor');
      try {
        await channel.invokeMethod('requestUsageStatsPermission');
        if (!mounted) return;
        await _checkPermissions();
      } catch (e) {
        ErrorHandler.logError(
          'Onboarding: Error requesting usage stats permission',
          error: e,
        );
      }
    });
  }

  /// Sync location settings in background without blocking UI.
  /// Tries GPS first; falls back to IP-based estimate if unavailable.
  /// Auto-selects calculation method, madhab, and high-latitude rule from
  /// country + latitude so the user gets correct times immediately.
  void _syncLocationInBackground() {
    Future.microtask(() async {
      try {
        double? lat;
        double? lng;
        String locationSource = 'device';
        String? countryCode;

        // Start IP estimation concurrently — runs while GPS is resolving.
        // IP gives reliable country code (actual geography vs. device locale setting).
        final ipFuture = EstimatedLocationService.fetchEstimatedLocation();

        final location = await PrayerServiceHelper.getCurrentLocation();
        if (location != null &&
            location.containsKey('latitude') &&
            location.containsKey('longitude')) {
          lat = location['latitude'];
          lng = location['longitude'];
        }

        // Await IP estimate (already running). Use its coordinates if GPS
        // failed, and always prefer its country code over device locale.
        final estimate = await ipFuture;
        if (estimate != null) {
          if (lat == null || lng == null) {
            lat = estimate.latitude;
            lng = estimate.longitude;
            locationSource = estimate.source;
          }
          countryCode = estimate.countryCode;
        }

        // Fall back to Platform locale country only when IP returned none.
        // Handles formats: "en_US", "zh_Hans_CN", "zh-Hans-CN", "ar_SA".
        if (countryCode == null) {
          try {
            final parts = Platform.localeName.split(RegExp(r'[-_.]'));
            countryCode = parts
                .skip(1)
                .firstWhere((p) => p.length == 2, orElse: () => '')
                .toUpperCase();
            if (countryCode.isEmpty) countryCode = null;
          } catch (_) {}
        }

        if (lat != null && lng != null) {
          final regionDefaults = PrayerDefaultsForRegion.forLocation(
            latitude: lat,
            longitude: lng,
            countryCode: countryCode,
          );
          final settings = PrayerTimeSettings(
            latitude: lat,
            longitude: lng,
            enabled: true,
            locationSource: locationSource,
            calculationMethod: regionDefaults.calculationMethod,
            madhab: regionDefaults.madhab,
            highLatitudeRule: regionDefaults.highLatitudeRule,
          );
          await StorageService.savePrayerSettings(settings);
          final prayerService = PrayerService();
          await prayerService.syncPrayerTimesToNative();
        }
      } catch (e) {
        ErrorHandler.logError(
          'Onboarding: Error fetching location in background',
          error: e,
        );
      }
    });
  }

  Widget _buildPageIndicators(int pageCount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(pageCount, (index) => _buildDot(index)),
    );
  }

  Widget _buildDot(int index) {
    final isActive = index == _currentPage;

    return AnimatedBuilder(
      animation: _glowAnimation,
      builder: (context, child) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          width: isActive ? 32 : 10,
          height: 10,
          decoration: BoxDecoration(
            gradient: isActive
                ? LinearGradient(
                    colors: [
                      AppConstants.primaryGreen,
                      AppConstants.primaryGreen.withValues(alpha: 0.8),
                    ],
                  )
                : null,
            color: isActive
                ? null
                : AppConstants.primaryGreen.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(5),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: AppConstants.primaryGreen.withValues(
                        alpha: _glowAnimation.value * 0.8,
                      ),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
        );
      },
    );
  }

  Widget _buildNavigationButtons(AppLocalizations l10n, int totalPages) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Row(
        children: [
          // Back button (show only on page 1+)
          if (_currentPage > 0)
            Expanded(
              child: _buildSecondaryButton(
                label: l10n.onboardingBack,
                onPressed: _previousPage,
              ),
            )
          else
            const Spacer(),

          if (_currentPage > 0) const SizedBox(width: 16),

          // Next/Get Started button
          Expanded(
            flex: 2,
            child: _buildPrimaryButton(
              label: _currentPage == totalPages - 1
                  ? l10n.onboardingGetStarted
                  : l10n.onboardingNext,
              onPressed: () => _nextPage(totalPages),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return AnimatedBuilder(
      animation: _glowAnimation,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppConstants.primaryGreen.withValues(
                  alpha: _glowAnimation.value * 0.6,
                ),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 18),
              backgroundColor: AppConstants.primaryGreen,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSecondaryButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 18),
        side: BorderSide(
          color: AppConstants.primaryGreen.withValues(alpha: 0.4),
          width: 1.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: AppConstants.textPrimary.withValues(alpha: 0.9),
        ),
      ),
    );
  }
}

/// Data class for onboarding page content
class _OnboardingPageData {
  final IconData icon;
  final String headline;
  final String body;
  final List<Color> gradientColors;
  final bool isPermissionPage;

  const _OnboardingPageData({
    required this.icon,
    required this.headline,
    required this.body,
    required this.gradientColors,
    this.isPermissionPage = false,
  });
}

class PermissionButtons extends StatelessWidget {
  final AppLocalizations l10n;
  final bool overlayGranted;
  final bool usageGranted;
  final VoidCallback onOverlayTap;
  final VoidCallback onUsageTap;

  const PermissionButtons({
    super.key,
    required this.l10n,
    required this.overlayGranted,
    required this.usageGranted,
    required this.onOverlayTap,
    required this.onUsageTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Android-only: overlay and usage permissions
        if (Platform.isAndroid) ...[
          _buildGlassPermissionButton(
            icon: Icons.layers_rounded,
            label: l10n.permissionOverlay,
            subtitle: l10n.permissionOverlaySubtitle,
            isGranted: overlayGranted,
            onTap: onOverlayTap,
          ),
          const SizedBox(height: 10),
          _buildGlassPermissionButton(
            icon: Icons.bar_chart_rounded,
            label: l10n.permissionUsage,
            subtitle: l10n.permissionUsageSubtitle,
            isGranted: usageGranted,
            onTap: onUsageTap,
          ),
        ],
      ],
    );
  }

  Widget _buildGlassPermissionButton({
    required IconData icon,
    required String label,
    String? subtitle,
    required bool isGranted,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: DecoratedBox(
            decoration: const BoxDecoration(),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 50),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isGranted
                      ? [
                          AppConstants.primaryGreen.withValues(alpha: 0.2),
                          AppConstants.primaryGreen.withValues(alpha: 0.1),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.1),
                          Colors.white.withValues(alpha: 0.05),
                        ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isGranted
                      ? AppConstants.primaryGreen.withValues(alpha: 0.5)
                      : Colors.white.withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  // Icon with animated background
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 50),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isGranted
                          ? AppConstants.primaryGreen.withValues(alpha: 0.2)
                          : AppConstants.primaryGreen.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      color: isGranted
                          ? AppConstants.primaryGreen
                          : AppConstants.primaryGreen.withValues(alpha: 0.8),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isGranted
                                ? AppConstants.textPrimary
                                : AppConstants.textPrimary.withValues(
                                    alpha: 0.9,
                                  ),
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: AppConstants.textSecondary.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Status indicator
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 100),
                    child: isGranted
                        ? Container(
                            key: const ValueKey('granted'),
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: AppConstants.success,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check,
                              size: 14,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            key: const ValueKey('pending'),
                            Icons.arrow_forward_ios,
                            color: AppConstants.textSecondary.withValues(
                              alpha: 0.6,
                            ),
                            size: 14,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
