import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/storage_service.dart';
import '../services/content_initializer.dart';
import '../services/content_scheduler.dart';
import '../services/analytics_service.dart';
import '../models/content_item.dart';
import '../utils/constants.dart';
import '../utils/themes.dart';
import '../utils/locale_helper.dart';

class InterventionOverlayScreen extends StatefulWidget {
  const InterventionOverlayScreen({super.key});

  @override
  State<InterventionOverlayScreen> createState() =>
      _InterventionOverlayScreenState();
}

class _InterventionOverlayScreenState extends State<InterventionOverlayScreen>
    with SingleTickerProviderStateMixin {
  static const platform = MethodChannel('com.example.hisn/overlay');

  ContentItem? _content;
  bool _isLoading = true;

  // Animation
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  // ignore: unused_field
  late Animation<double> _blurAnimation;

  @override
  void initState() {
    super.initState();
    _log('Screen initialized');

    // Setup animations
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _scaleAnimation = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );

    _blurAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    // Initial load logic...
    _tryInitialLoad();
  }

  void _tryInitialLoad() {
    try {
      // Try synchronous cache first
      final scheduledContent = StorageService.getNextScheduledContent();
      if (scheduledContent != null) {
        _log('🚀 INSTANT: Using pre-cached content!');
        _content = scheduledContent;
        _isLoading = false;
        // Track that this content was actually displayed
        StorageService.addToRecentlyShownIds(scheduledContent.id);
        _animationController.forward();
        _scheduleNextContentInBackground();
      } else {
        _log('⏳ No pre-cached content, falling back to async load');
        // DO NOT show fallback immediately if we can help it, try to load fast
        _initialize();
      }
    } catch (e) {
      _log('❌ Error in initState: $e');
      _content = _createFallbackContent();
      _isLoading = false;
      _animationController.forward();
    }
  }

  Future<void> _initialize() async {
    try {
      // Add safety timeout
      await Future.any([
        _initSequence(),
        Future.delayed(const Duration(seconds: 4), () {
          if (_isLoading && mounted) {
            _log('⚠️ Initialization timeout, forcing fallback');
            _content = _createFallbackContent();
            if (mounted) {
              setState(() => _isLoading = false);
              _animationController.forward();
            }
          }
        }),
      ]);
    } catch (e) {
      _log('❌ Error initializing: $e');
      if (mounted) {
        _content = _createFallbackContent();
        setState(() => _isLoading = false);
        _animationController.forward();
      }
    }
  }

  Future<void> _initSequence() async {
    // 1. Get blocked package (in parallel with storage init if possible, but keeping simple)
    try {
      // _blockedPackage = await platform
      //     .invokeMethod('getBlockedPackage')
      //     .timeout(const Duration(milliseconds: 500), onTimeout: () => null);
    } catch (_) {}

    // 2. Init Storage & Content
    await StorageService.init();
    // final settings = StorageService.loadSettings();
    // _displayDuration = settings.displayDuration;

    final initializer = ContentInitializer();
    await initializer.loadLocalContent(); // Fast lazy checks
  }

  ContentItem _createFallbackContent() {
    return ContentItem(
      id: 'fallback',
      type: 'quran',
      category: 'general',
      arabic: 'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
      reference: 'Opening of the Quran',
      length: 'short',
      tone: 'peaceful',
    );
  }

  void _log(String message) {
    if (kDebugMode) print('[InterventionOverlay] $message');
  }

  void _scheduleNextContentInBackground() {
    Future.microtask(() async {
      try {
        await StorageService.clearScheduledContent();
        await ContentScheduler().scheduleNextContent();
      } catch (e) {
        _log('Background schedule error: $e');
      }
    });
  }

  Future<void> _handleContinue() async {
    _log('User chose to continue');
    // Save stats...
    if (_content != null) {
      AnalyticsService().logUserAction(
        action: 'continue',
        contentId: _content!.id,
      );
      final stats = StorageService.loadStatistics();
      final updated = stats.recordInterruption(
        closedApp: false,
        contentId: _content!.id,
      );
      await StorageService.saveStatistics(updated);
    }

    // Reverse animation then close
    await _animationController.reverse();
    try {
      await platform.invokeMethod('continueToApp');
    } catch (_) {
      SystemNavigator.pop();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Premium Glassmorphism UI
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            Brightness.dark, // Dark icons for light background
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent, // Important for overlay
        body: Stack(
          children: [
            // 1. Background Blur & Dim (Dynamic depending on "friendliness")
            // Use a dark gradient background that looks premium
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFFFFFF), // Pure White
                      Color(0xFFF0F9FF), // Very Light Alice Blue (Fresh)
                    ],
                  ),
                ),
              ),
            ),

            // 2. Ambient background orbs
            Positioned(
              top: -100,
              right: -100,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(
                    0xFFFFF3E0, // Very soft cream/orange
                  ).withValues(alpha: 0.4),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
                  child: Container(color: Colors.transparent),
                ),
              ),
            ),

            // 2b. Secondary Ambient Orb (Bottom Left)
            Positioned(
              bottom: -50,
              left: -50,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(
                    0xFFE1F5FE,
                  ).withValues(alpha: 0.3), // Very light blue
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
                  child: Container(color: Colors.transparent),
                ),
              ),
            ),

            // 3. Main Content Card
            Center(
              child: _isLoading
                  ? const CircularProgressIndicator()
                  : AnimatedBuilder(
                      animation: _animationController,
                      builder: (context, child) {
                        return Opacity(
                          opacity: _fadeAnimation.value,
                          child: Transform.scale(
                            scale: _scaleAnimation.value,
                            child: _buildContentCard(),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContentCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.65), // Glassy White
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.8),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFFE1F5FE,
            ).withValues(alpha: 0.2), // Very subtle shadow
            blurRadius: 40,
            spreadRadius: 5,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32), // Clip for backdrop filter
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppConstants.primaryGreen.withValues(alpha: 0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  _content?.type == 'quran'
                      ? Icons.menu_book_rounded
                      : Icons.spa_rounded,
                  color: AppConstants.primaryGreen,
                  size: 32,
                ),
              ),
              const SizedBox(height: 24),

              // Arabic Text
              Text(
                _content?.arabic ?? '',
                style: AppThemes.arabicMedium.copyWith(
                  fontSize: 26,
                  color: const Color(0xFF2D3142), // Dark Blue-Grey
                  height: 1.6,
                ),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
              ),

              if (_content?.transliteration != null) ...[
                const SizedBox(height: 16),
                Text(
                  _content!.transliteration!,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    color: const Color(0xFF4F5D75), // Soft Grey
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],

              const SizedBox(height: 24),

              // Reference / Footer
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppConstants.primaryGreen.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _content?.reference ?? '',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppConstants.primaryGreen.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Navigation Button (Go to Source)
              if (_content != null && _content!.hasNavigationData)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: TextButton.icon(
                    onPressed: _handleNavigateToSource,
                    icon: const Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: AppConstants.primaryGreen,
                    ),
                    label: Text(
                      LocaleHelper.isArabic ? 'الذهاب للمصدر' : 'Go to Source',
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 14,
                        color: AppConstants.primaryGreen,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      backgroundColor: AppConstants.primaryGreen.withValues(
                        alpha: 0.08,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: AppConstants.primaryGreen.withValues(
                            alpha: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 8),

              // Continue Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _handleContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants
                        .primaryGreen, // Keep primary green for action
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    LocaleHelper.isArabic ? 'وتابع للتطبيق' : 'Continue to App',
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleNavigateToSource() async {
    _log('User chose to navigate to source');
    if (_content == null) return;

    // Log analytics
    AnalyticsService().logUserAction(
      action: 'navigate_to_source',
      contentId: _content!.id,
    );

    // Prepare navigation data
    final Map<String, dynamic> args = {'contentType': _content!.type};

    if (_content!.isQuran) {
      args['surahId'] = _content!.surahId;
      args['ayahNum'] = _content!.ayahNum;
    } else if (_content!.isSupplication) {
      args['categoryName'] = _content!.categoryName;
    }

    // Call native method
    try {
      await platform.invokeMethod('navigateToContent', args);
    } catch (e) {
      _log('Error navigating to source: $e');
      // Fallback to continue
      _handleContinue();
    }
  }
}
