// lib/services/content_manager.dart
// Content manager for loading and selecting Islamic content

import 'dart:math';

import '../models/content_item.dart';
import 'storage_service.dart';
import 'timing_service.dart';

/// ContentManager handles loading, caching, and selecting content.
///
/// Provides smart content selection based on user preferences,
/// time of day, and content variety.
class ContentManager {
  /// Singleton instance
  static final ContentManager _instance = ContentManager._internal();
  factory ContentManager() => _instance;
  ContentManager._internal();

  /// All loaded content items
  List<ContentItem> _allContent = [];

  /// Timing service for smart content selection
  final TimingService _timingService = TimingService();

  /// Recently shown content IDs (to avoid repetition)
  final List<String> _recentlyShown = [];

  /// Maximum items to track for repetition prevention
  static const int _recentlyShownLimit = 10;

  /// Random number generator
  final Random _random = Random();

  /// Initialize the content manager
  ///
  /// Loads content from storage. Content should be populated by ContentInitializer
  /// from API or bundled JSON files before calling this.
  Future<void> initialize() async {
    try {
      // Load from storage (populated by ContentInitializer)
      _allContent = StorageService.loadContentItems();

      if (_allContent.isEmpty) {
        print(
          '[ContentManager] ⚠️ No content in storage - ContentInitializer should populate first',
        );
        // Don't generate static content - let ContentInitializer handle API/bundled content
      }

      print('[ContentManager] Initialized with ${_allContent.length} items');
    } catch (e) {
      print('[ContentManager] Error during initialization: $e');
      // Content will be empty, getRandomContent() will return fallback
    }
  }

  /// Get a random content item based on preferences and settings
  ///
  /// [preferredTypes] - List of content types to filter by (quran, hadith, wisdom)
  /// [useSmartTiming] - Whether to prefer content matching current time category
  ContentItem getRandomContent({
    List<String>? preferredTypes,
    bool useSmartTiming = true,
  }) {
    if (_allContent.isEmpty) {
      // Return a fallback item if no content loaded
      print('[ContentManager] ⚠️ No content available, using fallback');
      return _getFallbackContent();
    }

    // Start with all content
    List<ContentItem> pool = List.from(_allContent);

    // Filter by content type preferences
    if (preferredTypes != null && preferredTypes.isNotEmpty) {
      pool = pool.where((item) => preferredTypes.contains(item.type)).toList();

      // If filtering resulted in empty pool, use all content
      if (pool.isEmpty) {
        pool = List.from(_allContent);
      }
    }

    // Apply smart timing if enabled
    if (useSmartTiming && pool.length > 3) {
      final currentCategory = _timingService.getCurrentTimeCategory();
      final timedContent = pool
          .where((item) => item.category == currentCategory)
          .toList();

      // Use timed content if we have enough variety (at least 2)
      if (timedContent.length >= 2) {
        pool = timedContent;
      }
    }

    // Remove recently shown items to avoid repetition
    if (_recentlyShown.isNotEmpty && pool.length > _recentlyShown.length) {
      pool = pool.where((item) => !_recentlyShown.contains(item.id)).toList();

      // If all have been shown recently, reset
      if (pool.isEmpty) {
        _recentlyShown.clear();
        pool = List.from(_allContent);
      }
    }

    // Select random item from pool
    final selected = pool[_random.nextInt(pool.length)];

    // Track as recently shown
    _recentlyShown.add(selected.id);
    if (_recentlyShown.length > _recentlyShownLimit) {
      _recentlyShown.removeAt(0);
    }

    print(
      '[ContentManager] Selected content: ${selected.id} (${selected.type})',
    );
    return selected;
  }

  /// Get content by specific type
  ContentItem? getContentByType(String type) {
    final filtered = _allContent.where((item) => item.type == type).toList();
    if (filtered.isEmpty) return null;
    return filtered[_random.nextInt(filtered.length)];
  }

  /// Get content by specific category
  ContentItem? getContentByCategory(String category) {
    final filtered = _allContent
        .where((item) => item.category == category)
        .toList();
    if (filtered.isEmpty) return null;
    return filtered[_random.nextInt(filtered.length)];
  }

  /// Get all content items
  List<ContentItem> get allContent => List.unmodifiable(_allContent);

  /// Get count by type
  Map<String, int> get contentCountByType {
    final counts = <String, int>{};
    for (final item in _allContent) {
      counts[item.type] = (counts[item.type] ?? 0) + 1;
    }
    return counts;
  }

  /// Add new content items
  Future<void> addContent(List<ContentItem> newItems) async {
    _allContent.addAll(newItems);
    await StorageService.saveContentItems(_allContent);
    print('[ContentManager] Added ${newItems.length} new items');
  }

  /// Clear all content
  Future<void> clearContent() async {
    _allContent.clear();
    _recentlyShown.clear();
    await StorageService.saveContentItems([]);
    print('[ContentManager] All content cleared');
  }

  /// Get fallback content when nothing is available (emergency only)
  ContentItem _getFallbackContent() {
    return ContentItem(
      id: 'fallback',
      type: 'quran',
      category: 'general',
      arabic: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
      transliteration: 'Bismillahir Rahmanir Raheem',
      english: 'In the name of Allah, the Most Gracious, the Most Merciful.',
      reference: 'Al-Fatiha 1:1',
      length: 'short',
      tone: 'peaceful',
    );
  }
}
