// lib/services/storage_service.dart
// Storage service for persisting app data using SharedPreferences and Hive

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/app_settings.dart';
import '../models/blocked_app.dart';
import '../models/user_statistics.dart';
import '../models/content_item.dart';
import '../utils/constants.dart';

/// StorageService handles all local data persistence for the app.
///
/// Uses SharedPreferences for simple key-value storage and Hive for
/// complex object storage like content items.
class StorageService {
  // Private constructor to prevent instantiation
  StorageService._();

  // SharedPreferences instance
  static SharedPreferences? _prefs;

  // Hive boxes
  static Box? _contentBox;

  /// Initialize storage services (SharedPreferences and Hive)
  ///
  /// Must be called before any other storage operations.
  static Future<void> init() async {
    try {
      // Initialize SharedPreferences
      _prefs = await SharedPreferences.getInstance();
      print('[StorageService] SharedPreferences initialized');

      // Initialize Hive (should already be initialized in main.dart)
      // Register the ContentItem adapter
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(ContentItemAdapter());
        print('[StorageService] ContentItemAdapter registered');
      }

      // Open content box
      _contentBox = await Hive.openBox<ContentItem>(
        AppConstants.hiveContentBox,
      );
      print('[StorageService] Hive content box opened');

      print('[StorageService] Storage initialization complete');
    } catch (e) {
      print('[StorageService] Error during initialization: $e');
      rethrow;
    }
  }

  /// Ensure SharedPreferences is initialized
  static void _ensureInitialized() {
    if (_prefs == null) {
      throw StateError('StorageService not initialized. Call init() first.');
    }
  }

  // ================== Settings ==================

  /// Save app settings to storage
  static Future<void> saveSettings(AppSettings settings) async {
    _ensureInitialized();
    try {
      final jsonString = settings.toJsonString();
      await _prefs!.setString(AppConstants.keyAppSettings, jsonString);
      print('[StorageService] Settings saved');
    } catch (e) {
      print('[StorageService] Error saving settings: $e');
      rethrow;
    }
  }

  /// Load app settings from storage
  ///
  /// Returns default settings if none are saved.
  static AppSettings loadSettings() {
    _ensureInitialized();
    try {
      final jsonString = _prefs!.getString(AppConstants.keyAppSettings);
      if (jsonString == null || jsonString.isEmpty) {
        print('[StorageService] No saved settings, returning defaults');
        return AppSettings.defaults();
      }
      return AppSettings.fromJsonString(jsonString);
    } catch (e) {
      print('[StorageService] Error loading settings: $e');
      return AppSettings.defaults();
    }
  }

  // ================== Statistics ==================

  /// Save user statistics to storage
  static Future<void> saveStatistics(UserStatistics stats) async {
    _ensureInitialized();
    try {
      final jsonString = stats.toJsonString();
      await _prefs!.setString(AppConstants.keyUserStats, jsonString);
      print('[StorageService] Statistics saved');
    } catch (e) {
      print('[StorageService] Error saving statistics: $e');
      rethrow;
    }
  }

  /// Load user statistics from storage
  ///
  /// Returns initial statistics if none are saved.
  static UserStatistics loadStatistics() {
    _ensureInitialized();
    try {
      final jsonString = _prefs!.getString(AppConstants.keyUserStats);
      if (jsonString == null || jsonString.isEmpty) {
        print('[StorageService] No saved statistics, returning initial');
        return UserStatistics.initial();
      }
      return UserStatistics.fromJsonString(jsonString);
    } catch (e) {
      print('[StorageService] Error loading statistics: $e');
      return UserStatistics.initial();
    }
  }

  // ================== Blocked Apps ==================

  /// Save blocked apps list to storage
  static Future<void> saveBlockedApps(List<BlockedApp> apps) async {
    _ensureInitialized();
    try {
      final jsonList = apps.map((app) => app.toJson()).toList();
      final jsonString = json.encode(jsonList);
      await _prefs!.setString(AppConstants.keyBlockedApps, jsonString);
      print('[StorageService] Blocked apps saved (${apps.length} apps)');
    } catch (e) {
      print('[StorageService] Error saving blocked apps: $e');
      rethrow;
    }
  }

  /// Save raw list of package names for native accessibility service
  static Future<void> saveBlockedAppsListForNative(
    List<String> packageNames,
  ) async {
    _ensureInitialized();
    try {
      // We save as a simple JSON string list which typical JSON parsers can read
      // The key is "blocked_apps_list", which becomes "flutter.blocked_apps_list" in XML
      final jsonString = json.encode(packageNames);
      await _prefs!.setString('blocked_apps_list', jsonString);
      print('[StorageService] Saved native blocked list: $jsonString');
    } catch (e) {
      print('[StorageService] Error saving native blocked list: $e');
    }
  }

  /// Load blocked apps list from storage
  ///
  /// Returns empty list if none are saved.
  static List<BlockedApp> loadBlockedApps() {
    _ensureInitialized();
    try {
      final jsonString = _prefs!.getString(AppConstants.keyBlockedApps);
      if (jsonString == null || jsonString.isEmpty) {
        print('[StorageService] No saved blocked apps, returning empty list');
        return [];
      }
      final jsonList = json.decode(jsonString) as List<dynamic>;
      return jsonList
          .map((item) => BlockedApp.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      print('[StorageService] Error loading blocked apps: $e');
      return [];
    }
  }

  // ================== Content Items ==================

  /// Save content items to Hive storage
  static Future<void> saveContentItems(List<ContentItem> items) async {
    try {
      if (_contentBox == null) {
        throw StateError('Content box not initialized');
      }

      // Clear existing content and add new items
      await _contentBox!.clear();
      for (final item in items) {
        await _contentBox!.put(item.id, item);
      }
      print('[StorageService] Content items saved (${items.length} items)');
    } catch (e) {
      print('[StorageService] Error saving content items: $e');
      rethrow;
    }
  }

  /// Load content items from Hive storage
  ///
  /// Returns empty list if none are saved.
  static List<ContentItem> loadContentItems() {
    try {
      if (_contentBox == null) {
        print('[StorageService] Content box not initialized');
        return [];
      }

      final items = _contentBox!.values.cast<ContentItem>().toList();
      print('[StorageService] Loaded ${items.length} content items');
      return items;
    } catch (e) {
      print('[StorageService] Error loading content items: $e');
      return [];
    }
  }

  // ================== Last Update Date ==================

  /// Save the last content update date
  static Future<void> saveLastUpdateDate(DateTime date) async {
    _ensureInitialized();
    try {
      await _prefs!.setString(
        AppConstants.keyLastContentUpdate,
        date.toIso8601String(),
      );
      print('[StorageService] Last update date saved: $date');
    } catch (e) {
      print('[StorageService] Error saving last update date: $e');
      rethrow;
    }
  }

  /// Get the last content update date
  ///
  /// Returns null if never updated.
  static DateTime? getLastUpdateDate() {
    _ensureInitialized();
    try {
      final dateString = _prefs!.getString(AppConstants.keyLastContentUpdate);
      if (dateString == null || dateString.isEmpty) {
        return null;
      }
      return DateTime.parse(dateString);
    } catch (e) {
      print('[StorageService] Error getting last update date: $e');
      return null;
    }
  }

  // ================== Daily Interruption Count ==================

  /// Save today's interruption count
  static Future<void> saveDailyInterruptionCount(int count) async {
    _ensureInitialized();
    try {
      await _prefs!.setInt(AppConstants.keyDailyInterruptionCount, count);
      await _prefs!.setString(
        AppConstants.keyLastInterruptionDate,
        DateTime.now().toIso8601String().split('T')[0], // Just the date part
      );
    } catch (e) {
      print('[StorageService] Error saving daily count: $e');
      rethrow;
    }
  }

  /// Get today's interruption count (resets if new day)
  static int getDailyInterruptionCount() {
    _ensureInitialized();
    try {
      final lastDate = _prefs!.getString(AppConstants.keyLastInterruptionDate);
      final today = DateTime.now().toIso8601String().split('T')[0];

      // Reset if it's a new day
      if (lastDate != today) {
        return 0;
      }

      return _prefs!.getInt(AppConstants.keyDailyInterruptionCount) ?? 0;
    } catch (e) {
      print('[StorageService] Error getting daily count: $e');
      return 0;
    }
  }

  // ================== Onboarding ==================

  /// Check if onboarding is complete
  static bool isOnboardingComplete() {
    _ensureInitialized();
    return _prefs!.getBool(AppConstants.keyOnboardingComplete) ?? false;
  }

  /// Mark onboarding as complete
  static Future<void> setOnboardingComplete(bool complete) async {
    _ensureInitialized();
    await _prefs!.setBool(AppConstants.keyOnboardingComplete, complete);
  }

  // ================== Sequential Content Index ==================

  /// Key for storing the current content index for sequential display
  static const String _keyContentIndex = 'content_index';

  /// Save the current content index for sequential content selection
  static Future<void> saveContentIndex(int index) async {
    _ensureInitialized();
    try {
      await _prefs!.setInt(_keyContentIndex, index);
      print('[StorageService] Content index saved: $index');
    } catch (e) {
      print('[StorageService] Error saving content index: $e');
    }
  }

  /// Get the current content index for sequential content selection
  /// Returns 0 if not set
  static int getContentIndex() {
    if (_prefs == null) return 0;
    return _prefs!.getInt(_keyContentIndex) ?? 0;
  }

  // ================== Pre-Cached Content (Stay & Still) ==================

  /// Key for storing pre-cached content for instant overlay display
  static const String _keyScheduledContent = 'scheduled_content';

  /// Save pre-selected content for the next overlay display.
  /// This enables instant display without async loading.
  static Future<void> saveNextScheduledContent(ContentItem content) async {
    _ensureInitialized();
    try {
      final jsonString = json.encode(content.toJson());
      await _prefs!.setString(_keyScheduledContent, jsonString);
      print('[StorageService] ✅ Scheduled content saved: ${content.id}');
    } catch (e) {
      print('[StorageService] Error saving scheduled content: $e');
    }
  }

  /// Get pre-cached content synchronously for instant display.
  /// Returns null if no content is scheduled.
  static ContentItem? getNextScheduledContent() {
    if (_prefs == null) {
      print('[StorageService] ⚠️ Prefs not initialized for scheduled content');
      return null;
    }
    try {
      final jsonString = _prefs!.getString(_keyScheduledContent);
      if (jsonString == null || jsonString.isEmpty) {
        print('[StorageService] No scheduled content found');
        return null;
      }
      final jsonMap = json.decode(jsonString) as Map<String, dynamic>;
      final content = ContentItem.fromJson(jsonMap);
      print('[StorageService] ✅ Retrieved scheduled content: ${content.id}');
      return content;
    } catch (e) {
      print('[StorageService] Error getting scheduled content: $e');
      return null;
    }
  }

  /// Check if there is scheduled content available (sync check).
  static bool hasScheduledContent() {
    if (_prefs == null) return false;
    final jsonString = _prefs!.getString(_keyScheduledContent);
    return jsonString != null && jsonString.isNotEmpty;
  }

  /// Clear scheduled content after it's been displayed.
  static Future<void> clearScheduledContent() async {
    _ensureInitialized();
    await _prefs!.remove(_keyScheduledContent);
    print('[StorageService] Scheduled content cleared');
  }

  // ================== Clear Data ==================

  /// Clear all stored data (for debugging/reset)
  static Future<void> clearAll() async {
    _ensureInitialized();
    await _prefs!.clear();
    if (_contentBox != null) {
      await _contentBox!.clear();
    }
    print('[StorageService] All data cleared');
  }
}
