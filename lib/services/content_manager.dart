// lib/services/content_manager.dart
// Simple cache accessor for content items loaded by ContentInitializer

import 'package:flutter/foundation.dart';

import '../models/content_item.dart';

import 'storage_service.dart';

/// ContentManager is a simple cache accessor for content items.
///
/// Content is loaded by ContentInitializer and stored via StorageService.
/// This class provides convenient synchronous access to cached content
/// for components like the home screen that need to look up content by ID.
class ContentManager {
  /// Singleton instance
  static final ContentManager _instance = ContentManager._internal();
  factory ContentManager() => _instance;
  ContentManager._internal();

  /// Cached content list (for backwards compatibility)
  List<ContentItem> _allContent = [];

  /// Recently shown content IDs (to avoid repetition)
  final List<String> _recentlyShown = [];

  /// Maximum items to track for repetition prevention
  static const int _recentlyShownLimit = 10;

  /// Synchronous access for backwards compatibility
  /// Falls back to cached content if available
  ContentItem getRandomContent({
    List<String>? preferredTypes,
    bool useSmartTiming = true,
  }) {
    // If we have cached content, use it for synchronous access
    if (_allContent.isNotEmpty) {
      int currentIndex = StorageService.getContentIndex();

      if (currentIndex >= _allContent.length) {
        currentIndex = 0;
      }

      final selected = _allContent[currentIndex];
      final nextIndex = (currentIndex + 1) % _allContent.length;
      StorageService.saveContentIndex(nextIndex);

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

    // No cached content - return fallback
    if (kDebugMode) {
      print('[ContentManager] ⚠️ No cached content, using fallback');
    }
    return _getFallbackContent();
  }

  /// Get content by type (synchronous)
  ContentItem? getContentByType(String type) {
    final filtered = _allContent.where((item) => item.type == type).toList();
    if (filtered.isEmpty) {
      return null;
    }
    return filtered.first;
  }

  /// Get content by category (synchronous)
  ContentItem? getContentByCategory(String category) {
    final filtered = _allContent
        .where((item) => item.category == category)
        .toList();
    if (filtered.isEmpty) {
      return null;
    }
    return filtered.first;
  }

  /// Get content by its unique ID
  /// Searches the in-memory cache for fast synchronous access
  ContentItem? getContentById(String id) {
    if (_allContent.isEmpty) {
      if (kDebugMode) {
        print('[ContentManager] ⚠️ Cache empty when looking up ID: $id');
      }
      return null;
    }
    try {
      return _allContent.firstWhere((item) => item.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Prime the cache with content items (called by ContentInitializer)
  /// This populates the in-memory cache for synchronous lookups
  void setContent(List<ContentItem> items) {
    _allContent = List.from(items);
    if (kDebugMode) {
      print('[ContentManager] ✅ Cache primed with ${items.length} items');
    }
  }

  /// Get all cached content (read-only)
  List<ContentItem> get allContent => List.unmodifiable(_allContent);

  /// Get content counts by type
  Map<String, int> get contentCountByType {
    final counts = <String, int>{};
    for (final item in _allContent) {
      counts[item.type] = (counts[item.type] ?? 0) + 1;
    }
    return counts;
  }

  /// Add new content items to cache (in-memory only)
  void addContent(List<ContentItem> newItems) {
    _allContent.addAll(newItems);
    if (kDebugMode) {
      print('[ContentManager] Added ${newItems.length} new items');
    }
  }

  /// Clear all cached content (in-memory only)
  void clearContent() {
    _allContent.clear();
    _recentlyShown.clear();
    if (kDebugMode) {
      print('[ContentManager] All content cleared');
    }
  }

  /// Fallback content when nothing is available
  ContentItem _getFallbackContent() {
    return ContentItem(
      id: 'fallback',
      type: 'quran',
      category: 'general',
      arabic: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
      transliteration: 'Bismillahir Rahmanir Raheem',
      reference: 'Al-Fatiha 1:1',
      length: 'short',
      tone: 'peaceful',
    );
  }
}
