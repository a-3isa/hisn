// lib/services/content_scheduler.dart
// Content scheduling service for "Stay & Still" instant content display
// Simplified version with reduced redundancy

import 'package:flutter/foundation.dart';

import '../models/content_item.dart';
import 'storage_service.dart';

import 'content_manager.dart';

/// ContentScheduler pre-selects content to be displayed on the next overlay.
/// This enables instant content display without any async loading delay.
class ContentScheduler {
  /// Singleton instance
  static final ContentScheduler _instance = ContentScheduler._internal();
  factory ContentScheduler() => _instance;
  ContentScheduler._internal();

  /// Recently shown content IDs to avoid repetition (loaded lazily)
  List<String>? _recentlyShown;

  /// Schedule the next content to be displayed.
  /// Should be called after each overlay display or during app initialization.
  ///
  /// [force] - If true, schedules new content even if content already exists.
  Future<void> scheduleNextContent({bool force = false}) async {
    // Skip if content already scheduled (unless forced)
    if (!force && hasScheduledContent()) {
      if (kDebugMode) {
        print('[ContentScheduler] Content already scheduled, skipping.');
      }
      return;
    }

    if (kDebugMode) print('[ContentScheduler] 📅 Scheduling next content...');

    // Lazy load recently shown IDs
    _recentlyShown ??= _loadRecentlyShown();

    try {
      // Use cached content from ContentManager (populated from DB)
      final allContent = ContentManager().allContent;

      if (allContent.isEmpty) {
        if (kDebugMode) {
          print('[ContentScheduler] ⚠️ No content available to schedule');
        }
        return;
      }

      // Select content using sequential criteria
      final selected = _selectContent(allContent);

      // Save to storage for instant access
      await StorageService.saveNextScheduledContent(selected);

      if (kDebugMode) {
        print(
          '[ContentScheduler] ✅ Scheduled: ${selected.id} (${selected.type})',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        print('[ContentScheduler] ❌ Error scheduling content: $e');
      }
    }
  }

  /// Load recently shown IDs from storage (called once)
  List<String> _loadRecentlyShown() {
    try {
      final ids = StorageService.getRecentlyShownIds();
      if (kDebugMode) {
        print('[ContentScheduler] Loaded ${ids.length} recently shown IDs');
      }
      return ids;
    } catch (e) {
      if (kDebugMode) {
        print('[ContentScheduler] Error loading recently shown: $e');
      }
      return [];
    }
  }

  /// Select content sequentially based on stored index.
  /// Content is selected in order from the list, wrapping around when complete.
  ContentItem _selectContent(List<ContentItem> allContent) {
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

    if (kDebugMode) {
      print(
        '[ContentScheduler] Sequential selection: index $currentIndex -> ${selected.id} (${selected.type})',
      );
    }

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

  /// Initialize content scheduling if needed (lazy loading).
  /// This should be called before showing the overlay to ensure content exists.
  /// Alias for scheduleNextContent() for backwards compatibility.
  Future<void> initializeIfNeeded() async {
    await scheduleNextContent();
  }

  /// Alias for scheduleNextContent() for backwards compatibility.
  Future<void> ensureContentScheduled() async {
    await scheduleNextContent();
  }
}
