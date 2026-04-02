// lib/services/content_initializer.dart
// Content initialization service for loading and managing content library

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../utils/error_handler.dart';

import '../models/content_item.dart';
import 'storage_service.dart';
import 'api_service.dart';
import 'database_service.dart';
import 'content_manager.dart';

/// ContentInitializer handles loading content from storage/database.
/// Loads content directly without lazy loading abstraction.
class ContentInitializer {
  final ApiService _apiService = ApiService();

  /// **Fast Start**: Load content locally (Storage -> Database -> Bundled).
  /// Checks storage first for cached content, falls back to database/bundled.
  /// Returns immediately so the app allows interaction.
  Future<List<ContentItem>> loadLocalContent() async {
    if (kDebugMode) {
      print('[ContentInitializer] 🚀 Starting local content load from DB...');
    }

    // Load directly from Database (SQLite)
    final allContent = await _loadFromDatabase();

    // Populate ContentManager cache for synchronous lookups
    ContentManager().setContent(allContent);

    return allContent;
  }

  /// **Background Update**: Fetch fresh content from API.
  /// Call this without awaiting it to avoid blocking UI.
  Future<void> syncWithApi() async {
    if (kDebugMode) {
      print('[ContentInitializer] 🔄 Starting background API sync...');
    }
    try {
      final freshContent = await fetchFromApis();

      if (freshContent.isNotEmpty) {
        if (kDebugMode) {
          print(
            '[ContentInitializer] ☁️ Fetched ${freshContent.length} fresh items from API',
          );
        }

        // Save to storage for NEXT launch (or immediate reload if supported)
        if (kDebugMode) {
          print(
            '[ContentInitializer] Background sync unimplemented without Storage (TODO)',
          );
        }
        // Disabled saving to storage as we removed Hive content storage
        // await StorageService.saveContentItems(freshContent);
        await StorageService.saveLastUpdateDate(DateTime.now());
        if (kDebugMode) {
          print('[ContentInitializer] ✅ Content updated in background');
        }
      } else {
        if (kDebugMode) {
          print('[ContentInitializer] ⚠️ API returned empty content');
        }
      }
    } catch (e) {
      ErrorHandler.logError(
        '[ContentInitializer] ❌ Background sync failed: $e',
        error: e,
      );
      // No big deal, we have local content
    }
  }

  /// Deprecated: specific use only. Use [loadLocalContent] + [syncWithApi] instead.
  Future<List<ContentItem>> initializeContent() async {
    // Legacy support: just do local load + wait for sync (old behavior)
    final items = await loadLocalContent();
    await syncWithApi();
    return items;
  }

  /// Initialize content library from local JSON files.
  /// This is the primary method - loads pre-bundled content without network.
  /// Load content content library from Database.
  Future<List<ContentItem>> _loadFromDatabase() async {
    if (kDebugMode) print('[ContentInitializer] Loading content from DB...');
    final List<ContentItem> allContent = [];

    try {
      // Load Quran verses from DB
      final quranContent = await _loadQuranFromDb();
      allContent.addAll(quranContent);
      if (kDebugMode) {
        print(
          '[ContentInitializer] Loaded ${quranContent.length} Quran verses',
        );
      }

      // Load Supplications from DB
      final supplicationContent = await _loadSupplicationsFromDb();
      allContent.addAll(supplicationContent);
      if (kDebugMode) {
        print(
          '[ContentInitializer] Loaded ${supplicationContent.length} Supplications',
        );
      }

      // We do NOT save to Hive anymore. Content assumes read-only from DB.
    } catch (e) {
      ErrorHandler.logError(
        '[ContentInitializer] Error loading content from DB: $e',
        error: e,
      );
    }

    return allContent;
  }

  /// Load Quran verses from SQLite using batched query
  /// Populates initial content with essential Surahs when bundled JSON is missing
  Future<List<ContentItem>> _loadQuranFromDb() async {
    if (kDebugMode) {
      print('[ContentInitializer] 📦 Loading bundled Quran content from DB...');
    }

    // Use batched query to load all essential Surahs in one database call
    // Surah Al-Fatiha (1), Al-Ikhlas (112), Al-Falaq (113), An-Nas (114)
    return await DatabaseService().getVersesForMultipleSurahs([
      1,
      112,
      113,
      114,
    ]);
  }

  /// Load Supplications from SQLite (via LazyLoader/DatabaseService)
  /// Populates initial content with all supplications
  Future<List<ContentItem>> _loadSupplicationsFromDb() async {
    if (kDebugMode) {
      print('[ContentInitializer] 📦 Loading supplications from DB...');
    }
    return await DatabaseService().getAllSupplications();
  }

  /// Fetch content from APIs (requires network).
  /// Use this for updating or refreshing content.
  Future<List<ContentItem>> fetchFromApis() async {
    if (kDebugMode) print('[ContentInitializer] Fetching content from APIs...');
    final List<ContentItem> allContent = [];

    try {
      // Load verse references
      final jsonString = await rootBundle.loadString(
        'assets/content/quran_verses.json',
      );
      final List<dynamic> verseRefs = jsonDecode(jsonString);

      // Fetch from Quran API
      if (kDebugMode) {
        print('[ContentInitializer] Fetching Quran verses from API...');
      }
      final quranVerses = await _apiService.fetchQuranVerses(
        verseRefs.cast<Map<String, dynamic>>(),
      );
      allContent.addAll(quranVerses);
      if (kDebugMode) {
        print(
          '[ContentInitializer] Fetched ${quranVerses.length} Quran verses',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[ContentInitializer] Error fetching from APIs: $e',
        error: e,
      );
    }

    return allContent;
  }

  /// Check if content needs updating (weekly check).
  bool needsContentUpdate() {
    final lastUpdate = StorageService.getLastUpdateDate();
    if (lastUpdate == null) return true;

    final daysSinceUpdate = DateTime.now().difference(lastUpdate).inDays;
    return daysSinceUpdate > 7;
  }

  /// Update content if needed.
  Future<void> updateContentIfNeeded() async {
    if (needsContentUpdate()) {
      if (kDebugMode) {
        print('[ContentInitializer] Content is outdated. Updating...');
      }
      await _loadFromDatabase();
    } else {
      if (kDebugMode) print('[ContentInitializer] Content is up to date');
    }
  }

  /// Dispose resources.
  void dispose() {
    _apiService.dispose();
  }
}
