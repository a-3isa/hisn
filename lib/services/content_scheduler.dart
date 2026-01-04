// lib/services/content_scheduler.dart
// Content scheduling service for "Stay & Still" instant content display

import 'dart:math';

import '../models/content_item.dart';
import 'storage_service.dart';
import 'timing_service.dart';

/// ContentScheduler pre-selects content to be displayed on the next overlay.
/// This enables instant content display without any async loading delay.
class ContentScheduler {
  /// Singleton instance
  static final ContentScheduler _instance = ContentScheduler._internal();
  factory ContentScheduler() => _instance;
  ContentScheduler._internal();

  final TimingService _timingService = TimingService();
  final Random _random = Random();

  /// Recently shown content IDs to avoid repetition
  static final List<String> _recentlyShown = [];
  static const int _recentlyShownLimit = 10;

  /// Schedule the next content to be displayed.
  /// Should be called after each overlay display or during app initialization.
  Future<void> scheduleNextContent({
    List<String>? preferredTypes,
    bool useSmartTiming = true,
  }) async {
    print('[ContentScheduler] 📅 Scheduling next content...');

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

      // Track as recently shown
      _recentlyShown.add(selected.id);
      if (_recentlyShown.length > _recentlyShownLimit) {
        _recentlyShown.removeAt(0);
      }

      print(
        '[ContentScheduler] ✅ Scheduled: ${selected.id} (${selected.type})',
      );
    } catch (e) {
      print('[ContentScheduler] ❌ Error scheduling content: $e');
    }
  }

  /// Select content based on preferences and timing.
  ContentItem _selectContent(
    List<ContentItem> allContent, {
    List<String>? preferredTypes,
    bool useSmartTiming = true,
  }) {
    // Start with all content
    List<ContentItem> pool = List.from(allContent);

    // Filter by content type preferences
    if (preferredTypes != null && preferredTypes.isNotEmpty) {
      final filtered = pool
          .where((item) => preferredTypes.contains(item.type))
          .toList();
      if (filtered.isNotEmpty) {
        pool = filtered;
      }
    }

    // Apply smart timing if enabled
    if (useSmartTiming && pool.length > 3) {
      final currentCategory = _timingService.getCurrentTimeCategory();
      final timedContent = pool
          .where((item) => item.category == currentCategory)
          .toList();
      if (timedContent.length >= 2) {
        pool = timedContent;
      }
    }

    // Remove recently shown items to avoid repetition
    if (_recentlyShown.isNotEmpty && pool.length > _recentlyShown.length) {
      final notRecent = pool
          .where((item) => !_recentlyShown.contains(item.id))
          .toList();
      if (notRecent.isNotEmpty) {
        pool = notRecent;
      }
    }

    // Select random item from pool
    return pool[_random.nextInt(pool.length)];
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
