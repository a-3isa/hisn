// lib/screens/onboarding_screen.dart
// 3-screen onboarding flow for first-time users
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../l10n/app_localizations.dart';
import '../utils/constants.dart';
import '../utils/themes.dart';
import '../services/app_monitor_service.dart';
import '../services/analytics_service.dart';
import '../services/prayer_service.dart';
import '../services/prayer_service_helper.dart';
import '../services/storage_service.dart';
import '../models/prayer_time_settings.dart';
import 'app_selection_screen.dart';

/// OnboardingScreen shows a 4-page introduction to the app.
/// Only shown once on first launch.
/// Automatically follows system language (English/Arabic).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  /// Build pages with localized content
  List<_OnboardingPageData> _buildPages(AppLocalizations l10n) {
    return [
      _OnboardingPageData(
        icon: Icons.menu_book_rounded,
        headline: l10n.onboarding1Headline,
        body: l10n.onboarding1Body,
        arabicText: l10n.onboarding1Arabic,
      ),
      _OnboardingPageData(
        icon: Icons.fork_right_rounded,
        headline: l10n.onboarding2Headline,
        body: l10n.onboarding2Body,
        arabicText: l10n.onboarding2Arabic,
      ),
      _OnboardingPageData(
        icon: Icons.trending_up_rounded,
        headline: l10n.onboarding3Headline,
        body: l10n.onboarding3Body,
        arabicText: l10n.onboarding3Arabic,
      ),
      _OnboardingPageData(
        icon: Icons.security_rounded,
        headline: l10n.onboarding4Headline,
        body: l10n.onboarding4Body,
        arabicText: l10n.onboarding4Arabic,
        isPermissionPage: true,
      ),
    ];
  }

  void _nextPage(int totalPages) {
    if (_currentPage < totalPages - 1) {
      _pageController.nextPage(
        duration: AppConstants.animationNormal,
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: AppConstants.animationNormal,
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _completeOnboarding() async {
    // Log analytics event
    AnalyticsService().logOnboardingComplete();

    // Don't mark as complete yet - waiting for app selection
    if (mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const AppSelectionScreen(isOnboarding: true),
        ),
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pages = _buildPages(l10n);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Align(
              alignment: isRtl ? Alignment.topLeft : Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TextButton(
                  onPressed: _completeOnboarding,
                  child: Text(
                    l10n.onboardingSkip,
                    style: TextStyle(
                      color: AppConstants.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),

            // Page content
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: pages.length,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                },
                itemBuilder: (context, index) {
                  return _buildPage(pages[index], l10n);
                },
              ),
            ),

            // Page indicators
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  pages.length,
                  (index) => _buildDot(index),
                ),
              ),
            ),

            // Navigation buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Row(
                children: [
                  // Back button (show only on page 1+)
                  if (_currentPage > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _previousPage,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          side: BorderSide(
                            color: AppConstants.primaryGreen.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(l10n.onboardingBack),
                      ),
                    )
                  else
                    const Spacer(),

                  if (_currentPage > 0) const SizedBox(width: 16),

                  // Next/Get Started button
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () => _nextPage(pages.length),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: AppConstants.primaryGreen,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        _currentPage == pages.length - 1
                            ? l10n.onboardingGetStarted
                            : l10n.onboardingNext,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPage(_OnboardingPageData page, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Icon with glow effect
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              color: AppConstants.primaryGreen.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(35),
              border: Border.all(
                color: AppConstants.primaryGreen.withValues(alpha: 0.3),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppConstants.primaryGreen.withValues(alpha: 0.2),
                  blurRadius: 40,
                  spreadRadius: 10,
                ),
              ],
            ),
            child: Icon(page.icon, size: 64, color: AppConstants.primaryGreen),
          ),

          const SizedBox(height: 48),

          // Arabic text (always shown as decorative Islamic text)
          Text(
            page.arabicText,
            style: AppThemes.arabicMedium.copyWith(
              color: AppConstants.secondaryGold,
            ),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 16),

          // Headline
          Text(
            page.headline,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppConstants.textPrimary,
              height: 1.2,
            ),
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 16),

          // Body text
          Text(
            page.body,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              color: AppConstants.textSecondary,
              height: 1.6,
            ),
            textAlign: TextAlign.center,
          ),

          // Permission buttons (only on permission page)
          if (page.isPermissionPage) ...[
            const SizedBox(height: 24),
            _buildPermissionButton(
              icon: Icons.layers_rounded,
              label: l10n.permissionOverlay,
              subtitle: l10n.permissionOverlaySubtitle,
              onTap: () => AppMonitorService().requestOverlayPermission(),
            ),
            const SizedBox(height: 10),
            _buildPermissionButton(
              icon: Icons.bar_chart_rounded,
              label: l10n.permissionUsage,
              subtitle: l10n.permissionUsageSubtitle,
              onTap: () => _requestUsageStatsPermission(),
            ),
            const SizedBox(height: 10),
            _buildPermissionButton(
              icon: Icons.notifications_active_rounded,
              label: l10n.permissionNotification,
              subtitle: l10n.permissionNotificationSubtitle,
              onTap: () async {
                final status = await Permission.notification.request();
                print('Notification permission status: $status');
              },
            ),
            const SizedBox(height: 10),
            _buildPermissionButton(
              icon: Icons.location_on_rounded,
              label: l10n.permissionLocation,
              subtitle: l10n.permissionLocationSubtitle,
              onTap: () async {
                // Request location permission
                final status = await Permission.location.request();
                print('Location permission status: $status');

                // If granted, automatically fetch location and save prayer settings
                if (status.isGranted) {
                  try {
                    final location =
                        await PrayerServiceHelper.getCurrentLocation();
                    if (location != null) {
                      // Save prayer settings with user's location
                      final settings = PrayerTimeSettings(
                        latitude: location['latitude']!,
                        longitude: location['longitude']!,
                        enabled: true,
                      );
                      await StorageService.savePrayerSettings(settings);

                      // Calculate and sync prayer times to native
                      final prayerService = PrayerService();
                      await prayerService.syncPrayerTimesToNative();

                      print(
                        'Prayer settings saved with location: ${location['latitude']}, ${location['longitude']}',
                      );
                    }
                  } catch (e) {
                    print('Error fetching location: $e');
                  }
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _requestUsageStatsPermission() async {
    const channel = MethodChannel('com.hesn.app/monitor');
    try {
      await channel.invokeMethod('requestUsageStatsPermission');
    } catch (e) {
      print('Error requesting usage stats permission: $e');
    }
  }

  Widget _buildPermissionButton({
    required IconData icon,
    required String label,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppConstants.overlayLight,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppConstants.primaryGreen.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppConstants.primaryGreen, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: AppConstants.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: AppConstants.textSecondary,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDot(int index) {
    final isActive = index == _currentPage;
    return AnimatedContainer(
      duration: AppConstants.animationFast,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      width: isActive ? 32 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: isActive
            ? AppConstants.primaryGreen
            : AppConstants.primaryGreen.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

/// Data class for onboarding page content
class _OnboardingPageData {
  final IconData icon;
  final String headline;
  final String body;
  final String arabicText;
  final bool isPermissionPage;

  const _OnboardingPageData({
    required this.icon,
    required this.headline,
    required this.body,
    required this.arabicText,
    this.isPermissionPage = false,
  });
}
