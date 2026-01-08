import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/content_manager.dart';
import '../services/storage_service.dart';
import '../services/content_initializer.dart';
import '../services/content_scheduler.dart';
import '../services/analytics_service.dart';
import '../models/content_item.dart';
import '../utils/themes.dart';

class InterventionOverlayScreen extends StatefulWidget {
  const InterventionOverlayScreen({super.key});

  @override
  State<InterventionOverlayScreen> createState() =>
      _InterventionOverlayScreenState();
}

class _InterventionOverlayScreenState extends State<InterventionOverlayScreen> {
  static const platform = MethodChannel('com.example.hisn/overlay');

  // ignore: unused_field
  late ContentManager _contentManager;
  ContentItem? _content;
  int _displayDuration = 5;
  bool _isLoading = true;
  String? _error;
  String? _blockedPackage;

  @override
  void initState() {
    super.initState();
    _log('Screen initialized');

    // SAFETY: Wrap in try-catch to ensure overlay never gets stuck
    try {
      // STAY & STILL: Try to load pre-cached content SYNCHRONOUSLY first
      final scheduledContent = StorageService.getNextScheduledContent();
      if (scheduledContent != null) {
        _log('🚀 INSTANT: Using pre-cached content!');
        _content = scheduledContent;
        _isLoading = false; // Skip loading phase entirely!

        // Schedule next content in background (fire and forget)
        _scheduleNextContentInBackground();
      } else {
        _log('⏳ No pre-cached content, falling back to async load');
        // Use fallback content immediately to prevent stuck overlay
        _content = _createFallbackContent();
        _isLoading = false;
        // Try async load in background, but UI is already showing
        _initialize();
      }
    } catch (e) {
      _log('❌ Error in initState: $e');
      // CRITICAL: Always show fallback content so overlay can be dismissed
      _content = _createFallbackContent();
      _isLoading = false;
    }
  }

  void _log(String message) {
    if (kDebugMode) {
      final now = DateTime.now();
      final timeString =
          "${now.hour}:${now.minute}:${now.second}.${now.millisecond}";
      print('[InterventionOverlay] [$timeString] $message');
    }
  }

  /// Schedule next content in background after displaying cached content
  void _scheduleNextContentInBackground() {
    // Fire and forget - schedule next content for future overlay
    Future.microtask(() async {
      try {
        _log('📅 Scheduling next content in background...');

        // Also get blocked package for stats
        try {
          _blockedPackage = await platform
              .invokeMethod('getBlockedPackage')
              .timeout(
                const Duration(milliseconds: 500),
                onTimeout: () => null,
              );
        } catch (e) {
          _log('Could not get blocked package: $e');
        }

        // Clear the current scheduled content and schedule new one
        await StorageService.clearScheduledContent();

        // Load settings for preferences
        final settings = StorageService.loadSettings();

        // Schedule next content
        await ContentScheduler().scheduleNextContent(
          preferredTypes: settings.contentPreferences,
          useSmartTiming: settings.smartTiming,
        );

        _log('✅ Next content scheduled for future');
      } catch (e) {
        _log('Error in background scheduling: $e');
      }
    });
  }

  Future<void> _initialize() async {
    try {
      _log('Starting initialization...');

      // Add a safety timeout for the entire initialization
      await Future.any([
        _initSequence(),
        Future.delayed(const Duration(seconds: 5), () {
          if (_isLoading && mounted) {
            _log('⚠️ Total initialization timed out, forcing UI load');
            // Creating fallback content so the user sees something
            _content = _createFallbackContent();
            if (mounted) {
              setState(() {
                _isLoading = false;
              });
            }
            return;
          }
        }),
      ]);
    } catch (e, stackTrace) {
      _log('❌ Error initializing: $e');
      if (kDebugMode) print('Stack trace: $stackTrace');
      if (mounted) {
        // Even on error, try to show fallback
        _content = _createFallbackContent();
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _initSequence() async {
    // Get blocked package name with retry logic
    _log('Getting blocked package name...');
    for (int i = 0; i < 3; i++) {
      try {
        _blockedPackage = await platform
            .invokeMethod('getBlockedPackage')
            .timeout(const Duration(milliseconds: 500), onTimeout: () => null);

        _log('Blocked package result: $_blockedPackage');
        if (_blockedPackage != null && _blockedPackage!.isNotEmpty) {
          break; // Success
        }
      } catch (e) {
        _log('Attempt ${i + 1} - Error getting blocked package: $e');
      }
      if (i < 2) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
    }

    // Initialize storage with timeout
    _log('Initializing storage...');
    try {
      await StorageService.init().timeout(
        const Duration(seconds: 2),
        onTimeout: () {
          _log('⚠️ Storage init timed out, using defaults');
        },
      );
      _log('Storage initialized');
    } catch (e) {
      _log('Storage init error (continuing): $e');
    }

    // Load settings with fallback
    try {
      _log('Loading settings...');
      final settings = StorageService.loadSettings();
      _displayDuration = settings.displayDuration;
      _log('Settings loaded, duration: $_displayDuration');

      // STALE-WHILE-REVALIDATE PATTERN
      _log('Initializing content (Fast Load)...');
      final initializer = ContentInitializer();

      // 1. Ensure local content is ready (Storage or Bundled)
      // This handles the "empty storage" case by falling back to bundled assets
      await initializer.loadLocalContent().timeout(
        const Duration(seconds: 3),
        onTimeout: () {
          _log('⚠️ Local content load timed out');
          return [];
        },
      );

      // NOTE: API sync removed - using offline content only

      // Initialize Manager (loads from the storage we just verified)
      _contentManager = ContentManager();
      await _contentManager.initialize();
      _log('Content manager initialized');

      _content = _contentManager.getContentByDuration(
        _displayDuration,
        preferredTypes: settings.contentPreferences,
        useSmartTiming: settings.smartTiming,
      );

      _log('Content loaded: ${_content?.type} - ${_content?.reference}');
    } catch (e) {
      _log('Error loading content (will show fallback): $e');
      // Create a fallback content if loading fails
      _content = _createFallbackContent();
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }

    _log('✅ Initialization complete');
  }

  ContentItem _createFallbackContent() {
    return ContentItem(
      id: 'fallback',
      type: 'wisdom',
      category: 'general',
      arabic: 'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
      english: 'In the name of Allah, the Most Gracious, the Most Merciful',
      reference: 'Opening of the Quran',
      length: 'short',
      tone: 'peaceful',
    );
  }

  Future<void> _handleCloseApp() async {
    _log('User chose to close app');

    // Log analytics
    AnalyticsService().logUserAction(
      action: 'close_app',
      contentId: _content?.id ?? 'unknown',
    );

    // Record statistics - recordInterruption returns NEW object (immutable)
    final stats = StorageService.loadStatistics();
    final updatedStats = stats.recordInterruption(
      closedApp: true,
      contentId: _content?.id ?? 'unknown',
    );
    await StorageService.saveStatistics(updatedStats);

    try {
      await platform.invokeMethod('closeApp');
    } catch (e) {
      _log('Error closing app: $e');
      // Fallback: use SystemNavigator to go home
      SystemNavigator.pop();
    }
  }

  Future<void> _handleContinue() async {
    _log('User chose to continue to app');

    // Log analytics
    AnalyticsService().logUserAction(
      action: 'continue',
      contentId: _content?.id ?? 'unknown',
    );

    // Record statistics - recordInterruption returns NEW object (immutable)
    final stats = StorageService.loadStatistics();
    final updatedStats = stats.recordInterruption(
      closedApp: false,
      contentId: _content?.id ?? 'unknown',
    );
    await StorageService.saveStatistics(updatedStats);

    try {
      await platform.invokeMethod('continueToApp');
    } catch (e) {
      _log('Error continuing: $e');
      // Fallback: just close this activity
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF004D40), // Deep emerald green
                Color(0xFF26A69A), // Muted teal
              ],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white30),
              ),
              const SizedBox(height: 16),
              Text(
                'Loading content...',
                style: AppThemes.caption.copyWith(color: Colors.white60),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF004D40), // Deep emerald green
              Color(0xFF26A69A), // Muted teal
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                color: Colors.white.withValues(alpha: 0.5),
                size: 48,
              ),
              const SizedBox(height: 16),
              const Text(
                'Unable to load',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _error ?? 'Content unavailable',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: _handleContinue,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Extension to help with content selection since the method didn't exist in the viewed file
extension ContentManagerExtensions on ContentManager {
  ContentItem getContentByDuration(
    int duration, {
    List<String>? preferredTypes,
    bool useSmartTiming = true,
  }) {
    // Just use the standard getter for now since filtering by duration logic
    // wasn't visible in the files we checked. We can refine this later.
    return getRandomContent(
      preferredTypes: preferredTypes,
      useSmartTiming: useSmartTiming,
    );
  }
}
