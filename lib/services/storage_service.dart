// lib/services/storage_service.dart
// Storage service for persisting app data using Hive (Flutter) and SharedPreferences (native bridge)

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/blocked_app.dart';
import '../models/user_statistics.dart';
import '../models/content_item.dart';
import '../models/prayer_time_settings.dart';
import '../models/prayer_record.dart';
import '../utils/constants.dart';

/// StorageService handles all local data persistence for the app.
///
/// Uses Hive for Flutter-side storage and SharedPreferences for native code communication.
class StorageService {
  // Private constructor to prevent instantiation
  StorageService._();

  // SharedPreferences for native code communication (Kotlin can read this)
  static SharedPreferences? _nativePrefs;

  // Hive boxes (Flutter-only storage)
  static Box? _contentBox;
  static Box? _settingsBox;

  // Keys for settings box
  static const String _keyAppSettings = 'app_settings';
  static const String _keyUserStats = 'user_stats';
  static const String _keyBlockedApps = 'blocked_apps';
  static const String _keyLastContentUpdate = 'last_content_update';
  static const String _keyDailyInterruptionCount = 'daily_interruption_count';
  static const String _keyLastInterruptionDate = 'last_interruption_date';
  static const String _keyOnboardingComplete = 'onboarding_complete';
  static const String _keyContentIndex = 'content_index';
  static const String _keyScheduledContent = 'scheduled_content';
  static const String _keyRecentlyShownIds = 'recently_shown_content_ids';

  /// Initialize storage services (Hive + SharedPreferences for native bridge)
  ///
  /// Must be called before any other storage operations.
  static Future<void> init() async {
    try {
      // Initialize SharedPreferences for native code communication
      _nativePrefs = await SharedPreferences.getInstance();
      if (kDebugMode)
        print('[StorageService] SharedPreferences initialized (native bridge)');

      // Initialize Hive (should already be initialized in main.dart)
      // Register the ContentItem adapter
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(ContentItemAdapter());
        if (kDebugMode) print('[StorageService] ContentItemAdapter registered');
      }

      // Open content box
      _contentBox = await Hive.openBox<ContentItem>(
        AppConstants.hiveContentBox,
      );
      if (kDebugMode) print('[StorageService] Hive content box opened');

      // Open settings box for simple key-value storage
      _settingsBox = await Hive.openBox('settings');
      if (kDebugMode) print('[StorageService] Hive settings box opened');

      if (kDebugMode) print('[StorageService] Storage initialization complete');
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error during initialization: $e');
      rethrow;
    }
  }

  /// Ensure Hive boxes are initialized
  static void _ensureInitialized() {
    if (_settingsBox == null) {
      throw StateError('StorageService not initialized. Call init() first.');
    }
  }

  // ================== Settings ==================

  /// Save app settings to storage
  static Future<void> saveSettings(AppSettings settings) async {
    _ensureInitialized();
    try {
      final jsonString = settings.toJsonString();
      await _settingsBox!.put(_keyAppSettings, jsonString);
      if (kDebugMode) print('[StorageService] Settings saved');
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error saving settings: $e');
      rethrow;
    }
  }

  /// Load app settings from storage
  ///
  /// Returns default settings if none are saved.
  static AppSettings loadSettings() {
    _ensureInitialized();
    try {
      final jsonString = _settingsBox!.get(_keyAppSettings) as String?;
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode)
          print('[StorageService] No saved settings, returning defaults');
        return AppSettings.defaults();
      }
      return AppSettings.fromJsonString(jsonString);
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error loading settings: $e');
      return AppSettings.defaults();
    }
  }

  // ================== Statistics ==================

  /// Save user statistics to storage
  static Future<void> saveStatistics(UserStatistics stats) async {
    _ensureInitialized();
    try {
      final jsonString = stats.toJsonString();
      await _settingsBox!.put(_keyUserStats, jsonString);
      if (kDebugMode) print('[StorageService] Statistics saved');
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error saving statistics: $e');
      rethrow;
    }
  }

  /// Load user statistics from storage
  ///
  /// Returns initial statistics if none are saved.
  static UserStatistics loadStatistics() {
    _ensureInitialized();
    try {
      final jsonString = _settingsBox!.get(_keyUserStats) as String?;
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode)
          print('[StorageService] No saved statistics, returning initial');
        return UserStatistics.initial();
      }
      return UserStatistics.fromJsonString(jsonString);
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error loading statistics: $e');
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
      await _settingsBox!.put(_keyBlockedApps, jsonString);
      if (kDebugMode)
        print('[StorageService] Blocked apps saved (${apps.length} apps)');
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error saving blocked apps: $e');
      rethrow;
    }
  }

  /// Save raw list of package names for native accessibility service
  /// Uses SharedPreferences so Kotlin native code can read it
  static Future<void> saveBlockedAppsListForNative(
    List<String> packageNames,
  ) async {
    _ensureInitialized();
    try {
      // Write to SharedPreferences - this is what native Kotlin code reads
      // Key becomes "flutter.blocked_apps_list" in the XML
      final jsonString = json.encode(packageNames);
      await _nativePrefs!.setString('blocked_apps_list', jsonString);
      if (kDebugMode)
        print(
          '[StorageService] Saved native blocked list to SharedPrefs: $jsonString',
        );
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error saving native blocked list: $e');
    }
  }

  /// Load blocked apps list from storage
  ///
  /// Returns empty list if none are saved.
  static List<BlockedApp> loadBlockedApps() {
    _ensureInitialized();
    try {
      final jsonString = _settingsBox!.get(_keyBlockedApps) as String?;
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode)
          print('[StorageService] No saved blocked apps, returning empty list');
        return [];
      }
      final jsonList = json.decode(jsonString) as List<dynamic>;
      return jsonList
          .map((item) => BlockedApp.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error loading blocked apps: $e');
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
      if (kDebugMode)
        print('[StorageService] Content items saved (${items.length} items)');
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error saving content items: $e');
      rethrow;
    }
  }

  /// Load content items from Hive storage
  ///
  /// Returns empty list if none are saved.
  static List<ContentItem> loadContentItems() {
    try {
      if (_contentBox == null) {
        if (kDebugMode) print('[StorageService] Content box not initialized');
        return [];
      }

      final items = _contentBox!.values.cast<ContentItem>().toList();
      if (kDebugMode)
        print('[StorageService] Loaded ${items.length} content items');
      return items;
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error loading content items: $e');
      return [];
    }
  }

  // ================== Last Update Date ==================

  /// Save the last content update date
  static Future<void> saveLastUpdateDate(DateTime date) async {
    _ensureInitialized();
    try {
      await _settingsBox!.put(_keyLastContentUpdate, date.toIso8601String());
      if (kDebugMode) print('[StorageService] Last update date saved: $date');
    } catch (e) {
      if (kDebugMode)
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
      final dateString = _settingsBox!.get(_keyLastContentUpdate) as String?;
      if (dateString == null || dateString.isEmpty) {
        return null;
      }
      return DateTime.parse(dateString);
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error getting last update date: $e');
      return null;
    }
  }

  // ================== Daily Interruption Count ==================

  /// Save today's interruption count
  static Future<void> saveDailyInterruptionCount(int count) async {
    _ensureInitialized();
    try {
      await _settingsBox!.put(_keyDailyInterruptionCount, count);
      await _settingsBox!.put(
        _keyLastInterruptionDate,
        DateTime.now().toIso8601String().split('T')[0], // Just the date part
      );
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error saving daily count: $e');
      rethrow;
    }
  }

  /// Get today's interruption count (resets if new day)
  static int getDailyInterruptionCount() {
    _ensureInitialized();
    try {
      final lastDate = _settingsBox!.get(_keyLastInterruptionDate) as String?;
      final today = DateTime.now().toIso8601String().split('T')[0];

      // Reset if it's a new day
      if (lastDate != today) {
        return 0;
      }

      return (_settingsBox!.get(_keyDailyInterruptionCount) as int?) ?? 0;
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error getting daily count: $e');
      return 0;
    }
  }

  // ================== Onboarding ==================

  /// Check if onboarding is complete
  static bool isOnboardingComplete() {
    _ensureInitialized();
    return (_settingsBox!.get(_keyOnboardingComplete) as bool?) ?? false;
  }

  /// Mark onboarding as complete
  static Future<void> setOnboardingComplete(bool complete) async {
    _ensureInitialized();
    await _settingsBox!.put(_keyOnboardingComplete, complete);
  }

  // ================== Sequential Content Index ==================

  /// Save the current content index for sequential content selection
  /// Mirrors to SharedPreferences so native overlay can read it
  static Future<void> saveContentIndex(int index) async {
    _ensureInitialized();
    try {
      await _settingsBox!.put(_keyContentIndex, index);
      // Also save to SharedPreferences for native overlay to read
      await _nativePrefs!.setInt('content_index', index);
      if (kDebugMode) print('[StorageService] Content index saved: $index');
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error saving content index: $e');
    }
  }

  /// Get the current content index for sequential content selection
  /// Returns 0 if not set
  static int getContentIndex() {
    if (_settingsBox == null) return 0;
    return (_settingsBox!.get(_keyContentIndex) as int?) ?? 0;
  }

  // ================== Pre-Cached Content (Stay & Still) ==================

  /// Save pre-selected content for the next overlay display.
  /// This enables instant display without async loading.
  static Future<void> saveNextScheduledContent(ContentItem content) async {
    _ensureInitialized();
    try {
      final jsonString = json.encode(content.toJson());
      await _settingsBox!.put(_keyScheduledContent, jsonString);
      if (kDebugMode)
        print('[StorageService] ✅ Scheduled content saved: ${content.id}');
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error saving scheduled content: $e');
    }
  }

  /// Get pre-cached content synchronously for instant display.
  /// Returns null if no content is scheduled.
  static ContentItem? getNextScheduledContent() {
    if (_settingsBox == null) {
      if (kDebugMode)
        print(
          '[StorageService] ⚠️ Settings box not initialized for scheduled content',
        );
      return null;
    }
    try {
      final jsonString = _settingsBox!.get(_keyScheduledContent) as String?;
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode) print('[StorageService] No scheduled content found');
        return null;
      }
      final jsonMap = json.decode(jsonString) as Map<String, dynamic>;
      final content = ContentItem.fromJson(jsonMap);
      if (kDebugMode)
        print('[StorageService] ✅ Retrieved scheduled content: ${content.id}');
      return content;
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error getting scheduled content: $e');
      return null;
    }
  }

  /// Check if there is scheduled content available (sync check).
  static bool hasScheduledContent() {
    if (_settingsBox == null) return false;
    final jsonString = _settingsBox!.get(_keyScheduledContent) as String?;
    return jsonString != null && jsonString.isNotEmpty;
  }

  /// Clear scheduled content after it's been displayed.
  static Future<void> clearScheduledContent() async {
    _ensureInitialized();
    await _settingsBox!.delete(_keyScheduledContent);
    if (kDebugMode) print('[StorageService] Scheduled content cleared');
  }

  // ================== Recently Shown Content IDs ==================

  /// Save recently shown content IDs (for ContentScheduler)
  static Future<void> saveRecentlyShownIds(List<String> ids) async {
    _ensureInitialized();
    try {
      await _settingsBox!.put(_keyRecentlyShownIds, ids);
      if (kDebugMode)
        print('[StorageService] Saved ${ids.length} recently shown IDs');
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error saving recently shown IDs: $e');
    }
  }

  /// Load recently shown content IDs
  static List<String> getRecentlyShownIds() {
    if (_settingsBox == null) return [];
    try {
      final ids = _settingsBox!.get(_keyRecentlyShownIds);
      if (ids == null) return [];
      return List<String>.from(ids as List);
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error loading recently shown IDs: $e');
      return [];
    }
  }

  // ================== Prayer Settings ==================

  /// Save prayer time settings to storage
  static Future<void> savePrayerSettings(PrayerTimeSettings settings) async {
    _ensureInitialized();
    try {
      final jsonString = settings.toJsonString();
      await _settingsBox!.put('prayer_settings', jsonString);
      if (kDebugMode) print('[StorageService] Prayer settings saved');
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error saving prayer settings: $e');
      rethrow;
    }
  }

  /// Load prayer settings from storage
  ///
  /// Returns default settings if none are saved.
  static PrayerTimeSettings loadPrayerSettings() {
    _ensureInitialized();
    try {
      final jsonString = _settingsBox!.get('prayer_settings') as String?;
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode)
          print(
            '[StorageService] No saved prayer settings, returning defaults',
          );
        return PrayerTimeSettings.defaults();
      }
      return PrayerTimeSettings.fromJsonString(jsonString);
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error loading prayer settings: $e');
      return PrayerTimeSettings.defaults();
    }
  }

  // ================== Prayer Records ==================

  /// Save a prayer record to storage
  static Future<void> savePrayerRecord(PrayerRecord record) async {
    _ensureInitialized();
    try {
      final key = 'prayer_record_${record.key}';
      final jsonString = record.toJsonString();
      await _settingsBox!.put(key, jsonString);
      if (kDebugMode)
        print(
          '[StorageService] Prayer record saved: ${record.prayerName.displayName}',
        );
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error saving prayer record: $e');
      rethrow;
    }
  }

  /// Load a specific prayer record by key
  static PrayerRecord? loadPrayerRecord(String recordKey) {
    _ensureInitialized();
    try {
      final key = 'prayer_record_$recordKey';
      final jsonString = _settingsBox!.get(key) as String?;
      if (jsonString == null || jsonString.isEmpty) {
        return null;
      }
      return PrayerRecord.fromJsonString(jsonString);
    } catch (e) {
      if (kDebugMode) print('[StorageService] Error loading prayer record: $e');
      return null;
    }
  }

  /// Load prayer records for a date range
  ///
  /// Returns all records if no date range specified.
  static List<PrayerRecord> loadPrayerRecords({
    DateTime? startDate,
    DateTime? endDate,
  }) {
    _ensureInitialized();
    try {
      final records = <PrayerRecord>[];

      // Get all keys that start with 'prayer_record_'
      for (final key in _settingsBox!.keys) {
        if (key.toString().startsWith('prayer_record_')) {
          final jsonString = _settingsBox!.get(key) as String?;
          if (jsonString != null && jsonString.isNotEmpty) {
            try {
              final record = PrayerRecord.fromJsonString(jsonString);

              // Filter by date range if specified
              if (startDate != null && record.date.isBefore(startDate)) {
                continue;
              }
              if (endDate != null && record.date.isAfter(endDate)) {
                continue;
              }

              records.add(record);
            } catch (e) {
              if (kDebugMode)
                print('[StorageService] Error parsing prayer record: $e');
            }
          }
        }
      }

      if (kDebugMode)
        print('[StorageService] Loaded ${records.length} prayer records');
      return records;
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error loading prayer records: $e');
      return [];
    }
  }

  // ================== Prayer Times for Native Code ==================

  /// Save prayer times to SharedPreferences for native Kotlin code
  ///
  /// Native code will read these to schedule alarms
  static Future<void> savePrayerTimesForNative(
    Map<String, int> prayerTimes,
  ) async {
    _ensureInitialized();
    try {
      // Save each prayer time as milliseconds since epoch
      await _nativePrefs!.setInt('prayer_time_fajr', prayerTimes['fajr'] ?? 0);
      await _nativePrefs!.setInt(
        'prayer_time_dhuhr',
        prayerTimes['dhuhr'] ?? 0,
      );
      await _nativePrefs!.setInt('prayer_time_asr', prayerTimes['asr'] ?? 0);
      await _nativePrefs!.setInt(
        'prayer_time_maghrib',
        prayerTimes['maghrib'] ?? 0,
      );
      await _nativePrefs!.setInt('prayer_time_isha', prayerTimes['isha'] ?? 0);

      if (kDebugMode)
        print(
          '[StorageService] Prayer times saved to SharedPreferences for native code',
        );
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error saving prayer times for native: $e');
    }
  }

  /// Mark a prayer as completed in SharedPreferences (for native code to read)
  static Future<void> markPrayerCompletedForNative(String prayerName) async {
    _ensureInitialized();
    try {
      final today = DateTime.now().toIso8601String().split('T')[0];
      final key = 'prayer_completed_${today}_$prayerName';
      await _nativePrefs!.setBool(key, true);

      if (kDebugMode)
        print(
          '[StorageService] Prayer marked as completed in native storage: $prayerName',
        );
    } catch (e) {
      if (kDebugMode)
        print('[StorageService] Error marking prayer completed for native: $e');
    }
  }

  // ================== Clear Data ==================

  /// Clear all stored data (for debugging/reset)
  static Future<void> clearAll() async {
    _ensureInitialized();
    await _settingsBox!.clear();
    if (_contentBox != null) {
      await _contentBox!.clear();
    }
    if (kDebugMode) print('[StorageService] All data cleared');
  }
}
