// lib/services/content_manager.dart
// Content manager for loading and selecting Islamic content

import 'package:flutter/foundation.dart';

import '../models/content_item.dart';
import 'storage_service.dart';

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

  /// Recently shown content IDs (to avoid repetition)
  final List<String> _recentlyShown = [];

  /// Maximum items to track for repetition prevention
  static const int _recentlyShownLimit = 10;

  /// Initialize the content manager
  ///
  /// Loads content from storage. Content should be populated by ContentInitializer
  /// from API or bundled JSON files before calling this.
  Future<void> initialize() async {
    try {
      // Load from storage (populated by ContentInitializer)
      _allContent = StorageService.loadContentItems();

      if (_allContent.isEmpty) {
        if (kDebugMode) {
          print(
            '[ContentManager] ⚠️ No content in storage - ContentInitializer should populate first',
          );
        }
        // Don't generate static content - let ContentInitializer handle API/bundled content
      }

      if (kDebugMode)
        print('[ContentManager] Initialized with ${_allContent.length} items');
    } catch (e) {
      if (kDebugMode) print('[ContentManager] Error during initialization: $e');
      // Content will be empty, getRandomContent() will return fallback
    }
  }

  /// Get the next content item sequentially
  ///
  /// [preferredTypes] - List of content types to filter by (quran, hadith, wisdom)
  /// [useSmartTiming] - Whether to prefer content matching current time category (ignored for sequential)
  ContentItem getRandomContent({
    List<String>? preferredTypes,
    bool useSmartTiming = true,
  }) {
    if (_allContent.isEmpty) {
      // Return a fallback item if no content loaded
      if (kDebugMode)
        print('[ContentManager] ⚠️ No content available, using fallback');
      return _getFallbackContent();
    }

    // Get current index from storage for sequential selection
    int currentIndex = StorageService.getContentIndex();

    // Ensure index is within bounds
    if (currentIndex >= _allContent.length) {
      currentIndex = 0; // Wrap around to start
    }

    // Select content at current index
    final selected = _allContent[currentIndex];

    // Increment and save index for next time
    final nextIndex = (currentIndex + 1) % _allContent.length;
    StorageService.saveContentIndex(nextIndex);

    // Track as recently shown (for other methods that may use it)
    _recentlyShown.add(selected.id);
    if (_recentlyShown.length > _recentlyShownLimit) {
      _recentlyShown.removeAt(0);
    }

    if (kDebugMode) {
      print(
        '[ContentManager] Sequential selection: index $currentIndex -> ${selected.id} (${selected.type})',
      );
    }
    return selected;
  }

  /// Get content by specific type (returns first match)
  ContentItem? getContentByType(String type) {
    final filtered = _allContent.where((item) => item.type == type).toList();
    if (filtered.isEmpty) return null;
    return filtered.first;
  }

  /// Get content by specific category (returns first match)
  ContentItem? getContentByCategory(String category) {
    final filtered = _allContent
        .where((item) => item.category == category)
        .toList();
    if (filtered.isEmpty) return null;
    return filtered.first;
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
    if (kDebugMode)
      print('[ContentManager] Added ${newItems.length} new items');
  }

  /// Clear all content
  Future<void> clearContent() async {
    _allContent.clear();
    _recentlyShown.clear();
    await StorageService.saveContentItems([]);
    if (kDebugMode) print('[ContentManager] All content cleared');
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
