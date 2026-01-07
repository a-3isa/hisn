// lib/services/content_scheduler.dart
// Content scheduling service for "Stay & Still" instant content display

import 'package:shared_preferences/shared_preferences.dart';

import '../models/content_item.dart';
import 'storage_service.dart';

/// ContentScheduler pre-selects content to be displayed on the next overlay.
/// This enables instant content display without any async loading delay.
class ContentScheduler {
  /// Singleton instance
  static final ContentScheduler _instance = ContentScheduler._internal();
  factory ContentScheduler() => _instance;
  ContentScheduler._internal();

  /// Key for storing recently shown content IDs
  static const String _keyRecentlyShown = 'recently_shown_content_ids';

  /// Recently shown content IDs to avoid repetition
  List<String> _recentlyShown = [];
  static const int _recentlyShownLimit = 10;
  bool _initialized = false;

  /// Load recently shown IDs from storage
  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_keyRecentlyShown);
      if (stored != null) {
        _recentlyShown = List<String>.from(stored);
        print(
          '[ContentScheduler] Loaded ${_recentlyShown.length} recently shown IDs',
        );
      }
    } catch (e) {
      print('[ContentScheduler] Error loading recently shown: $e');
    }
    _initialized = true;
  }

  /// Save recently shown IDs to storage
  Future<void> _saveRecentlyShown() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_keyRecentlyShown, _recentlyShown);
    } catch (e) {
      print('[ContentScheduler] Error saving recently shown: $e');
    }
  }

  /// Schedule the next content to be displayed.
  /// Should be called after each overlay display or during app initialization.
  Future<void> scheduleNextContent({
    List<String>? preferredTypes,
    bool useSmartTiming = true,
  }) async {
    print('[ContentScheduler] 📅 Scheduling next content...');

    // Ensure we have loaded the recently shown list
    await _ensureInitialized();

    try {
      // Load all available content from storage
      final allContent = StorageService.loadContentItems();

      if (allContent.isEmpty) {
        print('[ContentScheduler] ⚠️ No content available to schedule');
        return;
      }

      // Select content using smart criteria
      final selected = _selectContent(
        allContent,
        preferredTypes: preferredTypes,
        useSmartTiming: useSmartTiming,
      );

      // Save to SharedPreferences for instant access
      await StorageService.saveNextScheduledContent(selected);

      // Track as recently shown (and persist it)
      _recentlyShown.add(selected.id);
      if (_recentlyShown.length > _recentlyShownLimit) {
        _recentlyShown.removeAt(0);
      }
      await _saveRecentlyShown();

      print(
        '[ContentScheduler] ✅ Scheduled: ${selected.id} (${selected.type})',
      );
    } catch (e) {
      print('[ContentScheduler] ❌ Error scheduling content: $e');
    }
  }

  /// Select content sequentially based on stored index.
  /// Content is selected in order from the list, wrapping around when complete.
  ContentItem _selectContent(
    List<ContentItem> allContent, {
    List<String>? preferredTypes,
    bool useSmartTiming = true,
  }) {
    // Get current index from storage
    int currentIndex = StorageService.getContentIndex();

    // Ensure index is within bounds
    if (currentIndex >= allContent.length) {
      currentIndex = 0; // Wrap around to start
    }

    // Select content at current index
    final selected = allContent[currentIndex];

    // Increment and save index for next time
    final nextIndex = (currentIndex + 1) % allContent.length;
    StorageService.saveContentIndex(nextIndex);

    print(
      '[ContentScheduler] Sequential selection: index $currentIndex -> ${selected.id} (${selected.type})',
    );

    return selected;
  }

  /// Check if content is already scheduled for the next overlay.
  bool hasScheduledContent() {
    return StorageService.hasScheduledContent();
  }

  /// Get the currently scheduled content (sync).
  ContentItem? getScheduledContent() {
    return StorageService.getNextScheduledContent();
  }

  /// Schedule content if not already scheduled.
  /// Good for initialization.
  Future<void> ensureContentScheduled({
    List<String>? preferredTypes,
    bool useSmartTiming = true,
  }) async {
    if (!hasScheduledContent()) {
      await scheduleNextContent(
        preferredTypes: preferredTypes,
        useSmartTiming: useSmartTiming,
      );
    } else {
      print('[ContentScheduler] Content already scheduled, skipping.');
    }
  }
}
