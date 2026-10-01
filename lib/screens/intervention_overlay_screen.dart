import 'dart:ui';
import 'dart:async';
import 'dart:io' show Platform;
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

import 'package:adhan/adhan.dart';
import '../services/prayer_service.dart';
import '../services/frequency_manager.dart';

class InterventionOverlayScreen extends StatefulWidget {
  const InterventionOverlayScreen({super.key});

  @override
  State<InterventionOverlayScreen> createState() =>
      _InterventionOverlayScreenState();
}

class _InterventionOverlayScreenState extends State<InterventionOverlayScreen>
    with SingleTickerProviderStateMixin {
  static const platform = MethodChannel('com.ahmed.hisn/overlay');

  ContentItem? _content;
  bool _isLoading = true;
  PrayerTimes? _prayerTimes;
  bool _chunkMarkedRead = false;

  // Animation
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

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

    // Initial load logic...
    _tryInitialLoad();
  }

  Future<void> _tryInitialLoad() async {
    try {
      // Try synchronous cache first
      final scheduledContent = StorageService.getNextScheduledContent();
      if (scheduledContent != null) {
        // [NEW] Validate that this content is still valid for NOW
        final isValid = await ContentScheduler().isContentValidForNow(
          scheduledContent,
        );

        if (isValid) {
          _log('🚀 INSTANT: Using pre-cached content!');
          _content = scheduledContent;
          if (mounted) {
            setState(() {
              _isLoading = false;
            });
            // Progression deferred until user checks "read" (see _applyProgressIfMarkedRead).
            unawaited(_animationController.forward());
          }
        } else {
          _log('⏳ Stale content detected, invalidating and reloading...');
          // Native Android progression owns scheduled payload lifecycle.
          if (!Platform.isAndroid) {
            await StorageService.clearScheduledContent();
          }
          // Fallback to async load
          await _initialize();
        }
      } else {
        _log('⏳ No pre-cached content, falling back to async load');
        // DO NOT show fallback immediately if we can help it, try to load fast
        await _initialize();
      }
    } catch (e) {
      _log('❌ Error in initState: $e');
      if (mounted) {
        setState(() {
          _content = _createFallbackContent();
          _isLoading = false;
        });
        unawaited(_animationController.forward());
      }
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
              unawaited(_animationController.forward());
            }
          }
        }),
      ]);
    } catch (e) {
      _log('❌ Error initializing: $e');
      if (mounted) {
        _content = _createFallbackContent();
        setState(() => _isLoading = false);
        unawaited(_animationController.forward());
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

    // [NEW] Fetch Prayer Times for UI validation
    try {
      _prayerTimes = await PrayerService().getTodayPrayerTimes();
    } catch (e) {
      _log('Error fetching prayer times: $e');
    }

    // [NEW] Enforce Frequency & Record Interruption
    try {
      final settings = StorageService.loadSettings();
      final freqManager = FrequencyManager();
      freqManager.initialize(settings.interruptionIntervalMinutes);

      // Check if we should actually be interrupting
      if (!freqManager.shouldInterrupt()) {
        _log('⚠️ Frequency limit not met. Closing overlay.');
        await _closeOverlay();
        return;
      }

      // If we are here, we are showing the overlay. Record it!
      await freqManager.recordInterruption();
    } catch (e) {
      _log('Error in frequency check: $e');
    }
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

  Future<void> _applyProgressIfMarkedRead() async {
    if (!_chunkMarkedRead) return;
    final content = _content;
    if (content == null || content.id == 'fallback') return;
    try {
      await StorageService.addToRecentlyShownIds(content.id);
      if (content.isQuran &&
          content.surahId != null &&
          content.ayahNum != null) {
        await StorageService.setLastReadFromVerse(
          surah: content.surahId!,
          ayah: content.ayahNum!,
        );
        if (Platform.isAndroid) {
          await StorageService.notifyNativeQuranPositionUpdated();
        }
      }
      await StorageService.clearScheduledContent();
      await ContentScheduler().scheduleNextContent(force: true);
    } catch (e) {
      _log('applyProgressIfMarkedRead error: $e');
    }
  }

  Future<void> _handleContinue() async {
    _log('User chose to continue');
    await _applyProgressIfMarkedRead();
    // Save stats...
    if (_content != null) {
      AnalyticsService().logUserAction(
        action: 'continue',
        contentId: _content!.id,
      );
      // Android native overlay already records interruption stats.
      if (!Platform.isAndroid) {
        final stats = StorageService.loadStatistics();
        final updated = stats.recordInterruption(
          closedApp: false,
          contentId: _content!.id,
        );
        await StorageService.saveStatistics(updated);
      }
    }

    // Reverse animation then close
    await _animationController.reverse();
    try {
      await platform.invokeMethod('continueToApp');
    } catch (_) {
      await SystemNavigator.pop();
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
      // Bar colours are deliberately omitted: statusBarColor and
      // systemNavigationBarColor map to Window.setStatusBarColor /
      // setNavigationBarColor, both deprecated in Android 15 and flagged by Play
      // Console. Under edge-to-edge the bars are already transparent, so only the
      // icon brightness still needs setting.
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness:
            Brightness.dark, // Dark icons for light background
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
          child: AnimatedOpacity(
            opacity: _chunkMarkedRead ? 0.88 : 1.0,
            duration: const Duration(milliseconds: 200),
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

                // T004: Content/text body tappable for navigation (Arabic, transliteration, reference)
                GestureDetector(
                  onTap: () {
                    if (_content != null && _content!.hasNavigationData) {
                      _handleNavigateToSource();
                    }
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Arabic Text
                      Text(
                        _content?.arabic ?? '',
                        style: AppThemes.arabicMedium.copyWith(
                          fontSize: 26,
                          color: _chunkMarkedRead
                              ? const Color(0xFF8A8A8A)
                              : const Color(0xFF2D3142),
                          height: 1.6,
                        ),
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                      ),
                      if (_content?.transliteration case final t?) ...[
                        const SizedBox(height: 16),
                        Text(
                          t,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            color: _chunkMarkedRead
                                ? const Color(0xFF9E9E9E)
                                : const Color(0xFF4F5D75),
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
                          color: AppConstants.primaryGreen.withValues(
                            alpha: _chunkMarkedRead ? 0.04 : 0.08,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _content?.reference ?? '',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: _chunkMarkedRead
                                ? const Color(0xFF78909C)
                                : AppConstants.primaryGreen.withValues(
                                    alpha: 0.8,
                                  ),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),
                CheckboxListTile(
                  value: _chunkMarkedRead,
                  onChanged: (v) {
                    setState(() => _chunkMarkedRead = v ?? false);
                  },
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  checkColor: Colors.white,
                  fillColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return AppConstants.primaryGreen;
                    }
                    return null;
                  }),
                  title: Text(
                    LocaleHelper.isArabic ? "تم" : "Done",
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 14,
                      color: const Color(0xFF2D3142),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Navigation Button (Go to Source)
                _buildNavigationButton(),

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
                      LocaleHelper.isArabic
                          ? 'وتابع للتطبيق'
                          : 'Continue to App',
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
      ),
    );
  }

  Future<void> _handleNavigateToSource() async {
    _log('User chose to navigate to source');
    final content = _content;
    if (content == null) return;

    await _applyProgressIfMarkedRead();

    // Log analytics
    AnalyticsService().logUserAction(
      action: 'navigate_to_source',
      contentId: content.id,
    );

    // Prepare navigation data
    final Map<String, dynamic> args = {'contentType': content.type};

    if (content.isQuran) {
      args['surahId'] = content.surahId;
      args['ayahNum'] = content.endAyahNum ?? content.ayahNum;
      if (content.ayahUQnumber != null) {
        args['ayahUQnumber'] = content.ayahUQnumber;
      }
      if (content.page != null) {
        args['page'] = content.page;
      }
    } else if (content.isSupplication) {
      final adhkarId = int.tryParse(content.id.split('_').last) ?? 0;
      args['adhkarId'] = adhkarId;
      args['categoryName'] = content.categoryName;
    }

    // Call native method
    try {
      await platform.invokeMethod('navigateToContent', args);
    } catch (e) {
      _log('Error navigating to source: $e');
      // Fallback to continue
      await _handleContinue();
    }
  }

  Future<void> _closeOverlay() async {
    try {
      await platform.invokeMethod('continueToApp');
    } catch (_) {
      await SystemNavigator.pop();
    }
  }

  Widget _buildNavigationButton() {
    // DEBUG PRINTS
    if (_content != null) {
      print(
        'DEBUG: Type=${_content!.type}, Cat=${_content!.categoryId}, HasNav=${_content!.hasNavigationData}',
      );
      if (_prayerTimes != null) {
        print(
          'DEBUG: Fajr=${_prayerTimes!.fajr}, Dhuhr=${_prayerTimes!.dhuhr}, Now=${DateTime.now()}',
        );
        print(
          'DEBUG: IsAfterFajr=${DateTime.now().isAfter(_prayerTimes!.fajr)}',
        );
        print(
          'DEBUG: IsBeforeDhuhr=${DateTime.now().isBefore(_prayerTimes!.dhuhr)}',
        );
        print('DEBUG: IsAfterAsr=${DateTime.now().isAfter(_prayerTimes!.asr)}');
        print(
          'DEBUG: IsBeforeMaghrib=${DateTime.now().isBefore(_prayerTimes!.maghrib)}',
        );
      } else {
        print('DEBUG: _prayerTimes is NULL');
      }
    }

    final content = _content;
    if (content == null || !content.hasNavigationData) {
      return const SizedBox.shrink();
    }

    bool shouldShow = false;
    final prayerTimes = _prayerTimes;

    // 1. Quran -> Always Show
    if (content.isQuran) {
      shouldShow = true;
    }
    // 2. Adhkar -> Strict Time Check
    else if (content.isSupplication) {
      if (content.categoryId == 1) {
        if (prayerTimes != null &&
            DateTime.now().isAfter(prayerTimes.fajr) &&
            DateTime.now().isBefore(prayerTimes.dhuhr)) {
          shouldShow = true;
        }
      } else if (content.categoryId == 2) {
        if (prayerTimes != null &&
            DateTime.now().isAfter(prayerTimes.asr) &&
            DateTime.now().isBefore(prayerTimes.maghrib)) {
          shouldShow = true;
        }
      }
    }

    print('DEBUG: ShouldShow=$shouldShow');

    if (!shouldShow) return const SizedBox.shrink();

    return Padding(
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          backgroundColor: AppConstants.primaryGreen.withValues(alpha: 0.08),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: AppConstants.primaryGreen.withValues(alpha: 0.2),
            ),
          ),
        ),
      ),
    );
  }
}
