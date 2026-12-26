// lib/services/storage_service.dart
// Storage service for persisting app data using SharedPreferences only (Flutter + native bridge)
// Migration: Hive removed per plan (001-core-flow); single persistence layer.

import 'package:injectable/injectable.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_monitor_service.dart';

import '../data/surah_static_data.dart';
import '../models/app_settings.dart';
import '../models/blocked_app.dart';
import '../models/user_statistics.dart';
import '../models/content_item.dart';
import '../models/prayer_time_settings.dart';
import '../models/prayer_record.dart';

import '../models/quran_verse.dart';
import '../utils/error_handler.dart';
import '../repositories/quran_index_repository.dart';

/// StorageService handles all local data persistence for the app.
///
/// **Purpose:**
/// Centralized storage management using Hive (Flutter) and SharedPreferences
/// (native bridge) for cross-platform data persistence.
///
/// **Architecture:**
/// - Static methods for singleton-like access
/// - Hive boxes for Flutter-only data (settings, bookmarks, etc.)
/// - SharedPreferences for native code communication (Kotlin/iOS can read)
/// - ValueNotifier for reactive settings updates
///
/// **Storage Strategy:**
/// - **Hive (Flutter-only):**
///   - App settings, blocked apps, bookmarks
///   - Content indices, recently shown IDs
///   - Adhkar counters, last read positions
///
/// - **SharedPreferences (Native-accessible):**
///   - Scheduled content (read by native ContentManager)
///   - User statistics (read by native services)
///   - Blocked apps list (read by native monitor service)
///   - Prayer times and completion tracking
///
/// **Key Features:**
/// - Thread-safe initialization
/// - Early return if already initialized
/// - Error handling with ErrorHandler
/// - Data export functionality (JSON)
/// - Clear all data functionality
///
/// **Privacy:**
/// - All data stored locally
/// - No external data transmission
/// - Clear all data option available
/// - Export data for user control
@lazySingleton
class StorageService {
  StorageService();

  // Initialization state tracking
  static bool _isInitialized = false;

  /// Check if storage is initialized
  static bool get isInitialized => _isInitialized;

  // SharedPreferences: single persistence (Flutter + native bridge)
  static SharedPreferences? _nativePrefs;

  /// Expose the cached SharedPreferences instance for internal use by other
  /// services (e.g. DatabaseService) that must NOT call
  /// SharedPreferences.getInstance() again — doing so risks a native file-lock
  /// deadlock on warm starts.
  static SharedPreferences? get prefsInstance => _nativePrefs;

  // Keys: hesn_ prefix for Flutter-only; native keys (blocked_apps_list, scheduled_content, etc.) shared
  static const String _keyAppSettings = 'hesn_app_settings';
  static const String _keyBlockedApps = 'hesn_blocked_apps';
  static const String _keyLastContentUpdate = 'hesn_last_content_update';
  static const String _keyDailyInterruptionCount =
      'hesn_daily_interruption_count';
  static const String _keyLastInterruptionDate = 'hesn_last_interruption_date';
  static const String _keyOnboardingComplete = 'hesn_onboarding_complete';
  static const String _keyContentIndex = 'hesn_content_index';
  static const String _keyScheduledContent =
      'scheduled_content'; // shared with native
  static const String _keyRecentlyShownIds = 'hesn_recently_shown_ids';
  static const String _keyAppLaunchCount = 'hesn_app_launch_count';
  static const String _keySmartAdhkarIndex = 'hesn_smart_adhkar_index';
  static const String _keyFavoriteAdhkarIndex = 'hesn_favorite_adhkar_index';
  static const String _keyGeneralAdhkarIndex = 'hesn_general_adhkar_index';
  static const String _keyAdhkarCategoryLastIndexPrefix =
      'hesn_adhkar_category_last_index_';
  static const String _keyAdhkarCounters = 'hesn_adhkar_counters';
  static const String _keyAdhkarLastReset = 'hesn_adhkar_last_reset';
  static const String _keyBookmarks = 'hesn_bookmarks';
  static const String _keyLastReadSurah = 'hesn_last_read_surah';
  static const String _keyLastReadAyah = 'hesn_last_read_ayah';
  static const String _keyLastReadPage = 'hesn_last_read_page';
  static const String _keyLastInterruptionTime = 'hesn_last_interruption_time';
  static const String _keyAdhkarCountersJson =
      'adhkar_counters_json'; // shared with native
  static const String _keyContentNeedsRefill =
      'content_needs_refill'; // Native sets this to true when supply empty
  static const String _keyLastContentNotificationDismissTime =
      'hesn_last_content_notification_dismiss_time';
  static const String _keyContentNotificationShowing =
      'hesn_content_notification_showing';
  static const String _keyContentNotificationShownAt =
      'hesn_content_notification_shown_at';
  static const String _keyContentNotificationNavigationArgs =
      'hesn_content_notification_navigation_args';
  static const String _keySebhaCount = 'hesn_sebha_count';
  // In-app review prompt (008-app-review-popup); keys per contracts/review-prompt-state.yaml
  static const String _keyReviewMainAppOpenCount =
      'hesn_review_main_app_open_count';
  static const String _keyReviewPromptStatus = 'hesn_review_prompt_status';
  static const String _keyReviewPromptLastDismissedCount =
      'hesn_review_prompt_last_dismissed_count';
  static const String dailyCheckMorningAdhkar = 'morning_adhkar';
  static const String dailyCheckEveningAdhkar = 'evening_adhkar';
  static const Set<String> _supportedDailyChecks = {
    dailyCheckMorningAdhkar,
    dailyCheckEveningAdhkar,
  };

  /// ValueNotifier for settings to listen to changes
  static final ValueNotifier<AppSettings> settingsNotifier = ValueNotifier(
    AppSettings.defaults(),
  );

  /// Derived notifier that only changes when theme or app language changes.
  static final ValueNotifier<({String theme, String? appLanguage})>
  themeLocaleNotifier = ValueNotifier((theme: 'dark', appLanguage: 'ar'));

  // Re-entrancy guard: prevents a second init() call from creating a new
  // SharedPreferences.getInstance() while the first one is still in-flight.
  // On warm starts the Dart isolate is recreated but the process stays alive,
  // so two rapid init() calls can deadlock on the native SharedPreferences
  // file-lock.
  static Completer<void>? _initCompleter;

  /// Initialize storage services (SharedPreferences only - single persistence)
  ///
  /// Must be called before any other storage operations.
  /// Returns early if already initialized to prevent redundant operations.
  /// Uses a Completer to ensure concurrent callers wait on the same Future
  /// instead of triggering parallel SharedPreferences.getInstance() calls.
  static Future<void> init() async {
    if (_isInitialized) {
      if (kDebugMode) {
        ErrorHandler.logInfo('StorageService: Already initialized, skipping');
      }
      return;
    }

    // If another init() call is already running, wait for it instead of
    // starting a second SharedPreferences.getInstance() — that causes a
    // deadlock on warm starts when the native side holds the file lock.
    if (_initCompleter != null) {
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'StorageService: init already in progress, waiting on existing Future',
        );
      }
      return _initCompleter!.future;
    }

    _initCompleter = Completer<void>();
    try {
      // Timeout increased from 3s to 8s: on warm starts the native
      // HesnMonitorService may be writing to SharedPreferences, holding the
      // file lock for several seconds. A 3s timeout expired right before the
      // native write finished, leaving the singleton in a partially-initialized
      // state that caused an indefinite hang on the next call.
      _nativePrefs = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 8),
      );
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'StorageService: SharedPreferences initialized (single persistence)',
        );
      }

      // Initialize notifier with loaded settings
      try {
        final settings = loadSettings();
        settingsNotifier.value = settings;
        themeLocaleNotifier.value = (
          theme: settings.theme,
          appLanguage: settings.appLanguage,
        );

        // CRITICAL: Sync settings to native SharedPreferences.
        // These writes are deferred to a fire-and-forget Future so that
        // init() completes as fast as possible — the native service reads
        // these values lazily, so a slight delay is acceptable.
        unawaited(_syncSettingsToNative(settings));
      } catch (e) {
        if (kDebugMode) {
          ErrorHandler.logError(
            '[StorageService] Error loading settings for notifier: $e',
          );
        }
      }

      _isInitialized = true;
      _initCompleter!.complete();

      if (kDebugMode) {
        ErrorHandler.logInfo('StorageService: Storage initialization complete');
      }
    } catch (e) {
      _initCompleter!.completeError(e);
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error during initialization (Completer state retained to prevent redundant native calls)',
          error: e,
        );
      }
      // 🔥 DO NOT set _initCompleter = null.
      // If the timeout hit but the native call is still stuck, setting it to null
      // would allow a SECOND native call to start, causing permanent deadlock.
      rethrow;
    }
  }

  /// Explicitly reset the initialization state.
  /// Call this ONLY when the user explicitly hits "Retry" in the UI.
  static void resetForRetry() {
    _initCompleter = null;
    _isInitialized = false;
    _nativePrefs = null;
  }

  /// Sync critical settings to native SharedPreferences in one batch.
  /// Called as fire-and-forget from init() so it doesn't block startup.
  static Future<void> _syncSettingsToNative(AppSettings settings) async {
    try {
      final prefs = _nativePrefs;
      if (prefs == null) return;

      await prefs.setInt(
        'interruption_interval_minutes',
        settings.interruptionIntervalMinutes,
      );
      await prefs.setInt(
        'content_notification_interval_minutes',
        settings.contentNotificationIntervalMinutes,
      );
      await prefs.setBool('adhan_muted', settings.adhanMuted);
      await prefs.setBool('adhan_vibrate', settings.adhanVibrate);
      await prefs.setBool('overlay_enabled', settings.overlayEnabled);
      await prefs.setInt(
        'overlay_display_duration_seconds',
        settings.displayDuration,
      );
      await prefs.setBool(
        'show_overlay_during_usage',
        settings.showOverlayDuringUsage,
      );
      await prefs.setBool(
        'content_enabled_quran',
        settings.isQuranEnabled,
      );
      await prefs.setBool(
        'content_enabled_adhkar',
        settings.isAdhkarEnabled,
      );
      await prefs.setString(
        'app_language',
        settings.appLanguage ?? 'ar',
      );
      await prefs.setBool(
        'onboarding_complete',
        prefs.getBool(_keyOnboardingComplete) ?? false,
      );

      if (kDebugMode) {
        final writtenValue = prefs.getInt('interruption_interval_minutes');
        ErrorHandler.logInfo(
          '[StorageService] ✓ Synced interval ${settings.interruptionIntervalMinutes} '
          'to native (verified: $writtenValue)',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Failed to sync settings to native: $e',
        error: e,
      );
    }
  }

  /// Reset initialization state for testing
  @visibleForTesting
  static Future<void> resetForTesting() async {
    _isInitialized = false;
    _nativePrefs = null;
    _initCompleter = null;
    settingsNotifier.value = AppSettings.defaults();
    themeLocaleNotifier.value = (theme: 'dark', appLanguage: 'ar');
  }

  /// Ensure storage is initialized
  static void _ensureInitialized() {
    if (_nativePrefs == null) {
      throw StateError('StorageService not initialized. Call init() first.');
    }
  }

  /// Read string from SharedPreferences (replaces Hive box get)
  static String? _getString(String key) => _nativePrefs!.getString(key);

  /// Write string to SharedPreferences (replaces Hive box put)
  static Future<void> _setString(String key, String value) =>
      _nativePrefs!.setString(key, value);

  /// Read int from SharedPreferences
  static int? _getInt(String key) => _nativePrefs!.getInt(key);

  /// Write int to SharedPreferences
  static Future<void> _setInt(String key, int value) =>
      _nativePrefs!.setInt(key, value);

  /// Read bool from SharedPreferences
  static bool? _getBool(String key) => _nativePrefs!.getBool(key);

  /// Write bool to SharedPreferences
  static Future<void> _setBool(String key, bool value) =>
      _nativePrefs!.setBool(key, value);

  /// Read List&lt;String&gt; from SharedPreferences (JSON-encoded for complex lists)
  static List<String>? _getStringList(String key) =>
      _nativePrefs!.getStringList(key);

  /// Write List&lt;String&gt; to SharedPreferences
  static Future<void> _setStringList(String key, List<String> value) =>
      _nativePrefs!.setStringList(key, value);

  /// Remove key
  static Future<void> _remove(String key) => _nativePrefs!.remove(key);

  /// Get all keys (for prayer_record_* iteration)
  static Set<String> _getKeys() => _nativePrefs!.getKeys();

  // ================== Settings ==================

  /// Save app settings to storage
  static Future<void> saveSettings(AppSettings settings) async {
    _ensureInitialized();
    try {
      final jsonString = settings.toJsonString();
      await _setString(_keyAppSettings, jsonString);

      // Update notifier
      settingsNotifier.value = settings;
      final currentThemeLocale = themeLocaleNotifier.value;
      if (currentThemeLocale.theme != settings.theme ||
          currentThemeLocale.appLanguage != settings.appLanguage) {
        themeLocaleNotifier.value = (
          theme: settings.theme,
          appLanguage: settings.appLanguage,
        );
      }

      // Sync to native preferences for Android accessibility service
      if (_nativePrefs != null) {
        await _nativePrefs!.setInt(
          'interruption_interval_minutes',
          settings.interruptionIntervalMinutes,
        );
        await _nativePrefs!.setInt(
          'content_notification_interval_minutes',
          settings.contentNotificationIntervalMinutes,
        );
        await _nativePrefs!.setBool('adhan_muted', settings.adhanMuted);
        await _nativePrefs!.setBool('adhan_vibrate', settings.adhanVibrate);
        await _nativePrefs!.setBool(
          'overlay_enabled',
          settings.overlayEnabled,
        );
        await _nativePrefs!.setInt(
          'overlay_display_duration_seconds',
          settings.displayDuration,
        );
        await _nativePrefs!.setBool(
          'show_overlay_during_usage',
          settings.showOverlayDuringUsage,
        );
        if (kDebugMode) {
          ErrorHandler.logInfo(
            '[StorageService] Synced show_overlay_during_usage=${settings.showOverlayDuringUsage} to native SharedPreferences',
          );
        }
        // T047: Sync content preferences for native
        await _nativePrefs!.setBool(
          'content_enabled_quran',
          settings.isQuranEnabled,
        );
        await _nativePrefs!.setBool(
          'content_enabled_adhkar',
          settings.isAdhkarEnabled,
        );

        // Sync app language to native SharedPreferences
        await _nativePrefs!.setString(
          'app_language',
          settings.appLanguage ?? 'ar',
        );

        // Verify the write
        final writtenValue = _nativePrefs!.getInt(
          'interruption_interval_minutes',
        );
        if (kDebugMode) {
          ErrorHandler.logInfo(
            '[StorageService] ✓ Synced interval to native: ${settings.interruptionIntervalMinutes} '
            '(verified: $writtenValue)',
          );
        }
      }

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'StorageService: Settings saved (and synced to native)',
        );
      }

      // Sync unlock duration to iOS App Group
      if (Platform.isIOS) {
        await AppMonitorService().syncUnlockDuration(
          settings.interruptionIntervalMinutes,
        );
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error saving settings',
          error: e,
        );
      }
      rethrow;
    }
  }

  /// Load app settings from storage
  ///
  /// Returns default settings if none are saved.
  static AppSettings loadSettings() {
    _ensureInitialized();
    try {
      final jsonString = _getString(_keyAppSettings);
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode) {
          debugPrint('[StorageService] No saved settings, returning defaults');
        }
        return AppSettings.defaults();
      }
      return AppSettings.fromJsonString(jsonString);
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error loading settings',
          error: e,
        );
      }
      return AppSettings.defaults();
    }
  }

  // ================== Statistics ==================

  /// Save user statistics to storage (SharedPreferences for native bridge)
  static Future<void> saveStatistics(UserStatistics stats) async {
    _ensureInitialized();
    try {
      final jsonString = stats.toJsonString();
      // Save to SharedPreferences so native Android code can also access it
      await _nativePrefs!.setString('user_stats', jsonString);
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'StorageService: Statistics saved to SharedPreferences',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error saving statistics',
          error: e,
        );
      }
      rethrow;
    }
  }

  /// Load user statistics from storage (SharedPreferences for native bridge)
  ///
  /// Returns initial statistics if none are saved.
  /// OPTIMIZATION: forceReload controls whether to call expensive reload().
  /// Set to false when you know native code hasn't changed the data.
  static Future<UserStatistics> loadStatisticsAsync({
    bool forceReload = true,
  }) async {
    _ensureInitialized();
    try {
      // OPTIMIZATION: Only reload when expecting native changes
      if (forceReload) {
        await _nativePrefs!.reload();
      }
      // Read from SharedPreferences (native Android code also writes here)
      final jsonString = _nativePrefs!.getString('user_stats');
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'StorageService: Loading stats, json: ${jsonString?.substring(0, (jsonString.length > 100 ? 100 : jsonString.length))}...',
        );
      }
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode) {
          ErrorHandler.logInfo(
            'StorageService: No saved statistics, returning initial',
          );
        }
        return UserStatistics.initial();
      }
      return UserStatistics.fromJsonString(jsonString);
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error loading statistics',
          error: e,
        );
      }
      return UserStatistics.initial();
    }
  }

  /// Synchronous version - may not have latest native changes
  static UserStatistics loadStatistics() {
    _ensureInitialized();
    try {
      final jsonString = _nativePrefs!.getString('user_stats');
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode) {
          ErrorHandler.logInfo(
            'StorageService: No saved statistics (sync), returning initial',
          );
        }
        return UserStatistics.initial();
      }
      return UserStatistics.fromJsonString(jsonString);
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error loading statistics',
          error: e,
        );
      }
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
      await _setString(_keyBlockedApps, jsonString);
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'StorageService: Blocked apps saved (${apps.length} apps)',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error saving blocked apps',
          error: e,
        );
      }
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
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'StorageService: Saved native blocked list to SharedPrefs: $jsonString',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error saving native blocked list',
          error: e,
        );
      }
    }
  }

  /// Load blocked apps list from storage
  ///
  /// Returns empty list if none are saved.
  static List<BlockedApp> loadBlockedApps() {
    _ensureInitialized();
    try {
      final jsonString = _getString(_keyBlockedApps);
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode) {
          ErrorHandler.logInfo(
            'StorageService: No saved blocked apps, returning empty list',
          );
        }
        return [];
      }
      final jsonList = json.decode(jsonString) as List<dynamic>;
      return jsonList
          .map((item) => BlockedApp.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error loading blocked apps',
          error: e,
        );
      }
      return [];
    }
  }

  // ================== Sebha (Tasbih) Counter ==================

  /// Save sebha (tasbih) count. Persisted so it survives app restarts.
  static Future<void> saveSebhaCount(int count) async {
    _ensureInitialized();
    try {
      if (_nativePrefs != null) {
        await _nativePrefs!.setInt(_keySebhaCount, count);
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error saving sebha count',
          error: e,
        );
      }
      rethrow;
    }
  }

  /// Load sebha (tasbih) count. Returns 0 if none saved.
  static int loadSebhaCount() {
    _ensureInitialized();
    try {
      if (_nativePrefs != null) {
        return _nativePrefs!.getInt(_keySebhaCount) ?? 0;
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error loading sebha count',
          error: e,
        );
      }
    }
    return 0;
  }

  // ================== Content Items ==================

  // ================== Last Update Date ==================

  /// Save the last content update date
  static Future<void> saveLastUpdateDate(DateTime date) async {
    _ensureInitialized();
    try {
      await _setString(_keyLastContentUpdate, date.toIso8601String());
      if (kDebugMode) {
        ErrorHandler.logInfo('StorageService: Last update date saved: $date');
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error saving last update date',
          error: e,
        );
      }
      rethrow;
    }
  }

  /// Get the last content update date
  ///
  /// Returns null if never updated.
  static DateTime? getLastUpdateDate() {
    _ensureInitialized();
    try {
      final dateString = _getString(_keyLastContentUpdate);
      if (dateString == null || dateString.isEmpty) {
        return null;
      }
      return DateTime.parse(dateString);
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error getting last update date',
          error: e,
        );
      }
      return null;
    }
  }

  // ================== Daily Interruption Count ==================

  /// Save today's interruption count
  static Future<void> saveDailyInterruptionCount(int count) async {
    _ensureInitialized();
    try {
      await _setInt(_keyDailyInterruptionCount, count);
      await _setString(
        _keyLastInterruptionDate,
        DateTime.now().toIso8601String().split('T')[0],
      );
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error saving daily count',
          error: e,
        );
      }
      rethrow;
    }
  }

  /// Get today's interruption count (resets if new day)
  static int getDailyInterruptionCount() {
    _ensureInitialized();
    try {
      final lastDate = _getString(_keyLastInterruptionDate);
      final today = DateTime.now().toIso8601String().split('T')[0];

      // Reset if it's a new day
      if (lastDate != today) {
        return 0;
      }

      return _getInt(_keyDailyInterruptionCount) ?? 0;
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error getting daily count',
          error: e,
        );
      }
      return 0;
    }
  }

  // ================== Last Interruption Time ==================

  /// Save last interruption timestamp for frequency manager persistence
  static Future<void> saveLastInterruptionTime(DateTime time) async {
    _ensureInitialized();
    try {
      await _setString(_keyLastInterruptionTime, time.toIso8601String());
      // Also sync to native for AccessibilityService
      await _nativePrefs!.setString(
        'last_interruption_time',
        time.toIso8601String(),
      );
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'StorageService: Last interruption time saved: $time',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error saving last interruption time',
          error: e,
        );
      }
    }
  }

  /// Load last interruption timestamp
  /// Returns null if never recorded
  static DateTime? loadLastInterruptionTime() {
    _ensureInitialized();
    try {
      final timeString = _getString(_keyLastInterruptionTime);
      if (timeString == null || timeString.isEmpty) {
        return null;
      }
      return DateTime.parse(timeString);
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'StorageService: Error loading last interruption time',
          error: e,
        );
      }
      return null;
    }
  }

  // ================== Onboarding ==================

  /// Check if onboarding is complete
  static bool isOnboardingComplete() {
    _ensureInitialized();
    return _getBool(_keyOnboardingComplete) ?? false;
  }

  /// Check if native content supply needs refilling
  static bool get contentNeedsRefill =>
      _nativePrefs?.getBool(_keyContentNeedsRefill) ?? false;

  /// Clear the content refill flag
  static Future<void> clearContentNeedsRefill() async {
    await _nativePrefs?.setBool(_keyContentNeedsRefill, false);
  }

  /// Mark onboarding as complete
  static Future<void> setOnboardingComplete(bool complete) async {
    _ensureInitialized();
    await _setBool(_keyOnboardingComplete, complete);
    // Sync to native so HesnMonitorService knows to allow notifications
    await _nativePrefs?.setBool('onboarding_complete', complete);
  }

  // ================== App Launch Count ==================

  /// Get the number of times the app has been launched
  static int getAppLaunchCount() {
    if (_nativePrefs == null) return 0;
    return _getInt(_keyAppLaunchCount) ?? 0;
  }

  /// Increment the app launch count
  static Future<void> incrementAppLaunchCount() async {
    _ensureInitialized();
    final current = getAppLaunchCount();
    await _setInt(_keyAppLaunchCount, current + 1);
    if (kDebugMode) {
      print('[StorageService] App launch count incremented to ${current + 1}');
    }
  }

  // ================== In-App Review Prompt (008-app-review-popup) ==================

  static const String reviewStatusNeverPrompted = 'never_prompted';
  static const String reviewStatusDismissed = 'dismissed';
  static const String reviewStatusAccepted = 'accepted';

  /// Main-app open count (only non-overlay launches). Used for review prompt timing.
  static int getReviewMainAppOpenCount() {
    if (_nativePrefs == null) return 0;
    return _getInt(_keyReviewMainAppOpenCount) ?? 0;
  }

  static Future<void> incrementReviewMainAppOpenCount() async {
    _ensureInitialized();
    final current = getReviewMainAppOpenCount();
    await _setInt(_keyReviewMainAppOpenCount, current + 1);
    if (kDebugMode) {
      ErrorHandler.logInfo(
        '[StorageService] Review main-app open count: ${current + 1}',
      );
    }
  }

  static String getReviewPromptStatus() {
    if (_nativePrefs == null) return reviewStatusNeverPrompted;
    return _getString(_keyReviewPromptStatus) ?? reviewStatusNeverPrompted;
  }

  static Future<void> setReviewPromptStatus(String status) async {
    _ensureInitialized();
    await _setString(_keyReviewPromptStatus, status);
  }

  static int getReviewPromptLastDismissedCount() {
    if (_nativePrefs == null) return 0;
    return _getInt(_keyReviewPromptLastDismissedCount) ?? 0;
  }

  static Future<void> setReviewPromptLastDismissedCount(int count) async {
    _ensureInitialized();
    await _setInt(_keyReviewPromptLastDismissedCount, count);
  }

  /// True when we should show the review prompt: 4th open (never_prompted) or every 4 opens after dismiss.
  static bool shouldShowReviewPrompt() {
    final count = getReviewMainAppOpenCount();
    if (count < 4) return false;
    final status = getReviewPromptStatus();
    if (status == reviewStatusAccepted) return false;
    if (status == reviewStatusNeverPrompted) return count == 4;
    if (status == reviewStatusDismissed) {
      final last = getReviewPromptLastDismissedCount();
      return count >= last + 4 && (count - last) % 4 == 0;
    }
    return false;
  }

  // ================== Sequential Content Index ==================

  /// Save the current content index for sequential content selection
  /// Mirrors to SharedPreferences so native overlay can read it
  static Future<void> saveContentIndex(int index) async {
    _ensureInitialized();
    try {
      await _setInt(_keyContentIndex, index);
      // Also save to SharedPreferences for native overlay to read
      await _nativePrefs!.setInt('content_index', index);
      if (kDebugMode) {
        print('[StorageService] Content index saved: $index');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving content index: $e',
        error: e,
      );
    }
  }

  /// Get the current content index for sequential content selection
  /// Returns 0 if not set
  static int getContentIndex() {
    if (_nativePrefs == null) return 0;
    return _getInt(_keyContentIndex) ?? 0;
  }

  // ================== Adhkar Sequential Indices ==================

  /// Get Adhkar index for a specific category (for Smart Adhkar)
  static int getSmartAdhkarIndex(int categoryId) {
    _ensureInitialized();
    try {
      final raw = _getString(_keySmartAdhkarIndex);
      final indices = raw != null ? json.decode(raw) as Map? : null;
      if (indices == null) return 0;
      return (indices[categoryId.toString()] as int?) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Save Adhkar index for a specific category
  static Future<void> saveSmartAdhkarIndex(int categoryId, int index) async {
    _ensureInitialized();
    try {
      final raw = _getString(_keySmartAdhkarIndex);
      final indices = Map<String, dynamic>.from(
        (raw != null ? json.decode(raw) as Map? : null) ?? {},
      );
      indices[categoryId.toString()] = index;
      await _setString(_keySmartAdhkarIndex, json.encode(indices));
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving smart adhkar index: $e',
        error: e,
      );
    }
  }

  /// Get Favorite Adhkar index
  static int getFavoriteAdhkarIndex() {
    _ensureInitialized();
    return _getInt(_keyFavoriteAdhkarIndex) ?? 0;
  }

  /// Save Favorite Adhkar index
  static Future<void> saveFavoriteAdhkarIndex(int index) async {
    _ensureInitialized();
    try {
      await _setInt(_keyFavoriteAdhkarIndex, index);
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving favorite adhkar index: $e',
        error: e,
      );
    }
  }

  /// Get General Adhkar index
  static int getGeneralAdhkarIndex() {
    _ensureInitialized();
    return _getInt(_keyGeneralAdhkarIndex) ?? 0;
  }

  /// Save General Adhkar index
  static Future<void> saveGeneralAdhkarIndex(int index) async {
    _ensureInitialized();
    try {
      await _setInt(_keyGeneralAdhkarIndex, index);
      // Also sync to native for overlay
      if (_nativePrefs != null) {
        await _nativePrefs!.setInt('hisn_content_index', index);
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving general adhkar index: $e',
        error: e,
      );
    }
  }

  static const String _keyAdhkarCategoryLastIndexDatePrefix =
      'hesn_adhkar_category_last_index_date_';

  /// Get last opened item index for a specific adhkar category.
  /// Returns 0 if the saved index is from a previous day (resets daily).
  static int getAdhkarCategoryLastIndex(int categoryId) {
    _ensureInitialized();
    final today = DateTime.now().toIso8601String().split('T')[0];
    final savedDate = _getString(
      '$_keyAdhkarCategoryLastIndexDatePrefix$categoryId',
    );
    if (savedDate != today) return 0;
    return _getInt('$_keyAdhkarCategoryLastIndexPrefix$categoryId') ?? 0;
  }

  /// Save last opened item index for a specific adhkar category.
  /// Stores the current date so the index resets daily.
  static Future<void> saveAdhkarCategoryLastIndex(
    int categoryId,
    int index,
  ) async {
    _ensureInitialized();
    try {
      final today = DateTime.now().toIso8601String().split('T')[0];
      await _setInt('$_keyAdhkarCategoryLastIndexPrefix$categoryId', index);
      await _setString(
        '$_keyAdhkarCategoryLastIndexDatePrefix$categoryId',
        today,
      );
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving category last index: $e',
        error: e,
      );
    }
  }

  // ================== Pre-Cached Content (Stay & Still) ==================

  /// Save pre-selected content for the next overlay display.
  /// This enables instant display without async loading.
  static Future<void> saveNextScheduledContent(ContentItem content) async {
    _ensureInitialized();
    try {
      final jsonString = json.encode(content.toJson());
      await _setString(_keyScheduledContent, jsonString);
      // Sync to native (Android) so overlay can use Flutter-scheduled content
      // Android reads from "flutter.scheduled_content" (see Constants.PrefKeys.SCHEDULED_CONTENT)
      if (_nativePrefs != null) {
        await _nativePrefs!.setString('scheduled_content', jsonString);
      }
      if (kDebugMode) {
        print('[StorageService] ✅ Scheduled content saved: ${content.id}');
      }

      // Sync to iOS App Group
      if (Platform.isIOS) {
        await AppMonitorService().syncAyahDataToAppGroup(content);
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving scheduled content: $e',
        error: e,
      );
    }
  }

  /// Get pre-cached content synchronously for instant display.
  /// Returns null if no content is scheduled.
  static ContentItem? getNextScheduledContent() {
    if (_nativePrefs == null) {
      if (kDebugMode) {
        print(
          '[StorageService] ⚠️ Settings box not initialized for scheduled content',
        );
      }
      return null;
    }
    try {
      final jsonString = _getString(_keyScheduledContent);
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode) {
          debugPrint('[StorageService] No scheduled content found');
        }
        return null;
      }
      final jsonMap = json.decode(jsonString) as Map<String, dynamic>;
      final content = ContentItem.fromJson(jsonMap);
      if (kDebugMode) {
        print('[StorageService] ✅ Retrieved scheduled content: ${content.id}');
      }
      return content;
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error getting scheduled content: $e',
        error: e,
      );
      return null;
    }
  }

  /// Last time the user dismissed the content notification (tap or swipe). Synced with native for eligibility.
  static int getLastContentNotificationDismissTime() {
    _ensureInitialized();
    try {
      if (_nativePrefs != null) {
        final native = _nativePrefs!.getInt(
          'last_content_notification_dismiss_time',
        );
        if (native != null && native > 0) return native;
      }
      final v = _getString(_keyLastContentNotificationDismissTime);
      if (v != null) {
        final parsed = int.tryParse(v);
        if (parsed != null) return parsed;
      }
      return 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> setLastContentNotificationDismissTime(int millis) async {
    _ensureInitialized();
    await _setString(_keyLastContentNotificationDismissTime, millis.toString());
    if (_nativePrefs != null) {
      if (kDebugMode) {
        print(
          '[StorageService] 📝 Setting notification dismiss time to native: $millis',
        );
      }
      await _nativePrefs!.setInt(
        'last_content_notification_dismiss_time',
        millis,
      );
    }
  }

  /// Whether a content notification is currently showing (don't send another until dismissed).
  /// Used by Flutter and native (Android) for eligibility.
  static bool getContentNotificationShowing() {
    _ensureInitialized();
    try {
      if (_nativePrefs != null) {
        final native = _nativePrefs!.getBool('content_notification_showing');
        if (kDebugMode) {
          print(
            '[StorageService] 🔍 Reading notification showing status from native: $native',
          );
        }
        if (native != null) return native;
      }
      return _getBool(_keyContentNotificationShowing) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setContentNotificationShowing(bool showing) async {
    _ensureInitialized();
    await _setBool(_keyContentNotificationShowing, showing);
    if (showing) {
      final now = DateTime.now().millisecondsSinceEpoch;
      await _setInt(_keyContentNotificationShownAt, now);
    }
    if (_nativePrefs != null) {
      if (kDebugMode) {
        print(
          '[StorageService] 📝 Setting notification showing status to native: $showing',
        );
      }
      await _nativePrefs!.setBool('content_notification_showing', showing);
      if (showing) {
        await _nativePrefs!.setInt(
          'content_notification_shown_at',
          DateTime.now().millisecondsSinceEpoch,
        );
      }
    }
  }

  /// Recovers from stale "showing=true" states when native callbacks were missed.
  /// Returns true when the stale flag was cleared.
  static Future<bool> recoverStaleContentNotificationShowing({
    required int intervalMinutes,
  }) async {
    _ensureInitialized();
    if (!getContentNotificationShowing()) return false;
    final now = DateTime.now().millisecondsSinceEpoch;
    final localShownAt = _getInt(_keyContentNotificationShownAt) ?? 0;
    final nativeShownAt =
        _nativePrefs?.getInt('content_notification_shown_at') ?? 0;
    final shownAt = nativeShownAt > 0 ? nativeShownAt : localShownAt;
    final fallbackShownAt = getLastContentNotificationDismissTime();
    final effectiveShownAt = shownAt > 0 ? shownAt : fallbackShownAt;
    if (effectiveShownAt <= 0) return false;

    final intervalMs = intervalMinutes > 0 ? intervalMinutes * 60 * 1000 : 0;
    final staleAfterMs = intervalMs > 0
        ? (intervalMs * 2).clamp(30 * 60 * 1000, 3 * 60 * 60 * 1000)
        : 2 * 60 * 60 * 1000;
    final elapsedMs = now - effectiveShownAt;
    if (elapsedMs < staleAfterMs) return false;

    if (kDebugMode) {
      print(
        '[StorageService] ♻️ Clearing stale content_notification_showing (elapsed=${elapsedMs}ms)',
      );
    }
    await setContentNotificationShowing(false);
    return true;
  }

  /// Store navigation args for content notification (so we can navigate when tapped)
  static Future<void> setContentNotificationNavigationArgs(
    Map<String, dynamic> args,
  ) async {
    _ensureInitialized();
    await _setString(_keyContentNotificationNavigationArgs, json.encode(args));
  }

  /// Get navigation args for content notification (returns null if none stored)
  static Map<String, dynamic>? getContentNotificationNavigationArgs() {
    _ensureInitialized();
    try {
      final jsonString = _getString(_keyContentNotificationNavigationArgs);
      if (jsonString == null || jsonString.isEmpty) return null;
      return json.decode(jsonString) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Clear navigation args after notification is handled
  static Future<void> clearContentNotificationNavigationArgs() async {
    _ensureInitialized();
    await _remove(_keyContentNotificationNavigationArgs);
  }

  /// Check if there is scheduled content available (sync check).
  static bool hasScheduledContent() {
    if (_nativePrefs == null) return false;
    final jsonString = _getString(_keyScheduledContent);
    return jsonString != null && jsonString.isNotEmpty;
  }

  /// Clear scheduled content after it's been displayed.
  /// Also clears native prefs so overlay/notification use the same source of truth.
  static Future<void> clearScheduledContent() async {
    _ensureInitialized();
    await _remove(_keyScheduledContent);
    if (_nativePrefs != null) {
      await _nativePrefs!.remove('scheduled_content');
    }
    if (kDebugMode) {
      print('[StorageService] Scheduled content cleared (Hive + native)');
    }
  }

  // ================== Recently Shown Content IDs ==================

  /// Save recently shown content IDs (for ContentScheduler)
  static Future<void> saveRecentlyShownIds(List<String> ids) async {
    _ensureInitialized();
    try {
      await _setStringList(_keyRecentlyShownIds, ids);
      if (kDebugMode) {
        print('[StorageService] Saved ${ids.length} recently shown IDs');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving recently shown IDs: $e',
        error: e,
      );
    }
  }

  /// Add a single content ID to recently shown list (called when content is displayed)
  static Future<void> addToRecentlyShownIds(String id) async {
    _ensureInitialized();
    try {
      final ids = getRecentlyShownIds();
      // Add to front, avoid duplicates
      ids.remove(id);
      ids.insert(0, id);
      // Limit to 10 items
      if (ids.length > 10) {
        ids.removeLast();
      }
      await saveRecentlyShownIds(ids);
      if (kDebugMode) {
        print(
          '[StorageService] Added $id to recently shown (${ids.length} total)',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error adding to recently shown: $e',
        error: e,
      );
    }
  }

  /// Load recently shown content IDs
  static List<String> getRecentlyShownIds() {
    if (_nativePrefs == null) return [];
    try {
      final ids = _getStringList(_keyRecentlyShownIds);
      return ids ?? [];
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error loading recently shown IDs: $e',
        error: e,
      );
      return [];
    }
  }

  // ================== Prayer Settings ==================

  /// Save prayer time settings to storage
  static Future<void> savePrayerSettings(PrayerTimeSettings settings) async {
    _ensureInitialized();
    try {
      final jsonString = settings.toJsonString();
      await _setString('hesn_prayer_settings', jsonString);
      await _nativePrefs?.setBool('prayer_enabled', settings.enabled);
      if (kDebugMode) {
        print('[StorageService] Prayer settings saved');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving prayer settings: $e',
        error: e,
      );
      rethrow;
    }
  }

  /// Load prayer settings from storage
  ///
  /// Returns default settings if none are saved.
  static PrayerTimeSettings loadPrayerSettings() {
    _ensureInitialized();
    try {
      final jsonString = _getString('hesn_prayer_settings');
      if (jsonString == null || jsonString.isEmpty) {
        if (kDebugMode) {
          debugPrint(
            '[StorageService] No saved prayer settings, returning defaults',
          );
        }
        return PrayerTimeSettings.defaults();
      }
      return PrayerTimeSettings.fromJsonString(jsonString);
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error loading prayer settings: $e',
        error: e,
      );
      return PrayerTimeSettings.defaults();
    }
  }

  // ================== Prayer Records ==================

  /// Save a prayer record to storage
  static Future<void> savePrayerRecord(PrayerRecord record) async {
    _ensureInitialized();
    try {
      final key = 'hesn_prayer_record_${record.key}';
      final jsonString = record.toJsonString();
      await _setString(key, jsonString);
      if (kDebugMode) {
        print(
          '[StorageService] Prayer record saved: ${record.prayerName.displayName}',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving prayer record: $e',
        error: e,
      );
      rethrow;
    }
  }

  /// Load a specific prayer record by key
  static PrayerRecord? loadPrayerRecord(String recordKey) {
    _ensureInitialized();
    try {
      final key = 'hesn_prayer_record_$recordKey';
      final jsonString = _getString(key);
      if (jsonString == null || jsonString.isEmpty) {
        return null;
      }
      return PrayerRecord.fromJsonString(jsonString);
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error loading prayer record: $e',
        error: e,
      );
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

      for (final key in _getKeys()) {
        if (key.startsWith('hesn_prayer_record_')) {
          final jsonString = _getString(key);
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
              if (kDebugMode) {
                ErrorHandler.logError(
                  '[StorageService] Error parsing prayer record: $e',
                );
              }
            }
          }
        }
      }

      if (kDebugMode) {
        print('[StorageService] Loaded ${records.length} prayer records');
      }
      return records;
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error loading prayer records: $e',
        error: e,
      );
      return [];
    }
  }

  // ================== Prayer Times for Native Code ==================

  /// Save prayer times to SharedPreferences for native Kotlin code
  ///
  /// Native code will read these to schedule alarms
  static Future<void> savePrayerTimesForNative(
    Map<String, int> nextPrayerTimes, {
    Map<String, int>? todayPrayerTimes,
  }) async {
    _ensureInitialized();
    try {
      // Save "next occurrence" prayer times for native alarm scheduling.
      await _nativePrefs!.setInt(
        'prayer_time_fajr',
        nextPrayerTimes['fajr'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_sunrise',
        nextPrayerTimes['sunrise'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_dhuhr',
        nextPrayerTimes['dhuhr'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_asr',
        nextPrayerTimes['asr'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_maghrib',
        nextPrayerTimes['maghrib'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_isha',
        nextPrayerTimes['isha'] ?? 0,
      );

      // Save today's actual prayer times for overlay windows/missed checks.
      final todayTimes = todayPrayerTimes ?? nextPrayerTimes;
      await _nativePrefs!.setInt(
        'prayer_time_today_fajr',
        todayTimes['fajr'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_today_sunrise',
        todayTimes['sunrise'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_today_dhuhr',
        todayTimes['dhuhr'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_today_asr',
        todayTimes['asr'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_today_maghrib',
        todayTimes['maghrib'] ?? 0,
      );
      await _nativePrefs!.setInt(
        'prayer_time_today_isha',
        todayTimes['isha'] ?? 0,
      );

      if (kDebugMode) {
        print(
          '[StorageService] Prayer times saved for native (next + today windows)',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving prayer times for native: $e',
        error: e,
      );
    }
  }

  /// Mark a prayer as completed in SharedPreferences (for native code to read)
  static Future<void> markPrayerCompletedForNative(String prayerName) async {
    _ensureInitialized();
    try {
      final today = DateTime.now().toIso8601String().split('T')[0];
      final key = 'prayer_completed_${today}_$prayerName';
      await _nativePrefs!.setBool(key, true);

      if (kDebugMode) {
        print(
          '[StorageService] Prayer marked as completed in native storage: $prayerName',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error marking prayer completed for native: $e',
        error: e,
      );
    }
  }

  /// Check if a prayer is marked as completed in Native SharedPreferences
  /// This is critical for syncing with the Overlay
  static Future<bool> isPrayerCompletedNative(
    String date,
    String prayerName,
  ) async {
    _ensureInitialized();
    try {
      // Must reload to ensure we get the latest update from Overlay Service
      await _nativePrefs!.reload();

      final key = 'prayer_completed_${date}_${prayerName.toLowerCase()}';
      // Native writes: "flutter.prayer_completed_..."
      // Plugin reads: "prayer_completed_..."
      final isCompleted = _nativePrefs!.getBool(key) ?? false;

      if (isCompleted && kDebugMode) {
        print(
          '[StorageService] Found native completion for $prayerName on $date',
        );
      }

      return isCompleted;
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error checking native prayer status: $e',
        error: e,
      );
      return false;
    }
  }

  /// Build the daily check completion key used by both Flutter and native code.
  static String buildDailyCheckCompletedKey({
    required DateTime date,
    required String checkName,
  }) {
    final dateString = date.toIso8601String().split('T')[0];
    return 'daily_check_completed_${dateString}_${checkName.toLowerCase()}';
  }

  /// Mark a daily check as completed in SharedPreferences.
  static Future<void> markDailyCheckCompletedForNative({
    required String checkName,
    DateTime? date,
  }) async {
    _ensureInitialized();
    final normalizedCheckName = checkName.toLowerCase();
    if (!_supportedDailyChecks.contains(normalizedCheckName)) {
      if (kDebugMode) {
        print(
          '[StorageService] Ignoring unsupported daily check completion write: $checkName',
        );
      }
      return;
    }

    try {
      final key = buildDailyCheckCompletedKey(
        date: date ?? DateTime.now(),
        checkName: normalizedCheckName,
      );
      await _nativePrefs!.setBool(key, true);
      if (kDebugMode) {
        print('[StorageService] Daily check marked completed: $key');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error marking daily check completed for native: $e',
        error: e,
      );
    }
  }

  /// Check if a daily check is completed in SharedPreferences.
  static Future<bool> isDailyCheckCompletedNative({
    required String checkName,
    DateTime? date,
    bool forceReload = true,
  }) async {
    _ensureInitialized();
    final normalizedCheckName = checkName.toLowerCase();
    if (!_supportedDailyChecks.contains(normalizedCheckName)) {
      if (kDebugMode) {
        print(
          '[StorageService] Unsupported daily check completion read: $checkName',
        );
      }
      return false;
    }

    try {
      if (forceReload) {
        await _nativePrefs!.reload();
      }
      final key = buildDailyCheckCompletedKey(
        date: date ?? DateTime.now(),
        checkName: normalizedCheckName,
      );
      return _nativePrefs!.getBool(key) ?? false;
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error checking daily check completion: $e',
        error: e,
      );
      return false;
    }
  }

  // ================== Adhkar Counters ==================

  /// Save adhkar counters to storage
  static Future<void> saveAdhkarCounters(Map<String, int> counters) async {
    _ensureInitialized();
    try {
      // 1. Save to SharedPreferences
      await _setString(_keyAdhkarCounters, json.encode(counters));

      // 2. Save to SharedPreferences as JSON (Native Bridge)
      // Native code expects key: "flutter.adhkar_counters_json"
      final jsonString = json.encode(counters);
      await _nativePrefs!.setString(_keyAdhkarCountersJson, jsonString);

      if (kDebugMode) {
        print(
          '[StorageService] Adhkar counters saved (synced to native): $jsonString',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving adhkar counters: $e',
        error: e,
      );
      rethrow;
    }
  }

  /// Load adhkar counters from storage (prioritizing Native changes)
  static Map<String, int> loadAdhkarCounters() {
    _ensureInitialized();
    try {
      // 1. Check Native SharedPreferences first (Native might have updated it)
      // We reload prefs to ensure we have the latest from Native
      if (_nativePrefs != null) {
        // _nativePrefs.reload() is async, but we can't await here easily if we want sync return.
        // Ideally, call reload() before calling this.
        // For now, we rely on the fact that simple reads might be cached,
        // but we'll try to use the latest if available.
        final jsonString = _nativePrefs!.getString(_keyAdhkarCountersJson);
        if (jsonString != null && jsonString.isNotEmpty) {
          try {
            final Map<String, dynamic> jsonMap = json.decode(jsonString);
            // Convert to Map<String, int>
            return jsonMap.map((key, value) => MapEntry(key, value as int));
          } catch (e) {
            if (kDebugMode) {
              ErrorHandler.logError(
                '[StorageService] Error parsing native counters: $e',
              );
            }
          }
        }
      }

      // 2. Fallback to Hive
      final raw = _getString(_keyAdhkarCounters);
      if (raw == null || raw.isEmpty) return {};
      final decoded = json.decode(raw) as Map<String, dynamic>;
      return Map<String, int>.from(
        decoded.map((k, v) => MapEntry(k.toString(), v as int)),
      );
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error loading adhkar counters: $e',
        error: e,
      );
      return {};
    }
  }

  /// Save adhkar last reset date
  static Future<void> saveAdhkarLastResetDate(DateTime date) async {
    _ensureInitialized();
    try {
      await _setString(_keyAdhkarLastReset, date.toIso8601String());
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving adhkar reset date: $e',
        error: e,
      );
    }
  }

  /// Get adhkar last reset date
  static DateTime? getAdhkarLastResetDate() {
    _ensureInitialized();
    try {
      final dateString = _getString(_keyAdhkarLastReset);
      if (dateString == null || dateString.isEmpty) {
        return null;
      }
      return DateTime.parse(dateString);
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error getting adhkar reset date: $e',
        error: e,
      );
      return null;
    }
  }

  // ================== Bookmarks ==================

  /// Save bookmarks to storage
  static Future<void> saveBookmarks(List<QuranVerse> bookmarks) async {
    _ensureInitialized();
    try {
      final jsonList = bookmarks.map((b) => b.toMap()).toList();
      final jsonString = json.encode(jsonList);
      await _setString(_keyBookmarks, jsonString);
      if (kDebugMode) {
        print('[StorageService] Bookmarks saved (${bookmarks.length} items)');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving bookmarks: $e',
        error: e,
      );
      rethrow;
    }
  }

  /// Load bookmarks from storage
  static List<QuranVerse> loadBookmarks() {
    _ensureInitialized();
    try {
      final jsonString = _getString(_keyBookmarks);
      if (jsonString == null || jsonString.isEmpty) {
        return [];
      }
      final jsonList = json.decode(jsonString) as List<dynamic>;
      return jsonList
          .map((item) => QuranVerse.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error loading bookmarks: $e',
        error: e,
      );
      return [];
    }
  }

  /// Add a bookmark
  static Future<void> addBookmark(QuranVerse verse) async {
    try {
      final bookmarks = loadBookmarks();
      // Check if already exists (compare by unique properties)
      final exists = bookmarks.any(
        (b) =>
            b.surahNumber == verse.surahNumber &&
            b.ayaNumber == verse.ayaNumber,
      );

      if (!exists) {
        bookmarks.add(verse);
        await saveBookmarks(bookmarks);
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error adding bookmark: $e',
        error: e,
      );
    }
  }

  /// Remove a bookmark
  static Future<void> removeBookmark(QuranVerse verse) async {
    try {
      final bookmarks = loadBookmarks();
      bookmarks.removeWhere(
        (b) =>
            b.surahNumber == verse.surahNumber &&
            b.ayaNumber == verse.ayaNumber,
      );
      await saveBookmarks(bookmarks);
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error removing bookmark: $e',
        error: e,
      );
    }
  }

  /// Check if a verse is bookmarked
  static bool isBookmarked(QuranVerse verse) {
    try {
      final bookmarks = loadBookmarks();
      return bookmarks.any(
        (b) =>
            b.surahNumber == verse.surahNumber &&
            b.ayaNumber == verse.ayaNumber,
      );
    } catch (e) {
      return false;
    }
  }

  // ================== Quran Last Read Position (Unified System) ==================
  //
  // Two keys keep overlay, notification, and home "last read" in sync:
  // - flutter.quran_content_index: next verse to show (overlay/notification); advances after each display.
  // - flutter.quran_last_displayed_index: last verse actually shown (home reads this so it matches overlay/notification).
  // When user sets "last read", both are set. Overlay/notification set last_displayed when they show content.
  // Flutter reloads native prefs (loadLastReadPositionFresh) before reading so it sees native updates.
  //
  // T022: Progress writes use SharedPreferences directly (no heavy async chains). Native ContentManager.kt
  // uses commit() for synchronous persistence. Flutter platform channel calls typically complete in <100ms.

  /// Read an int value from SharedPreferences, tolerating native Kotlin `Long` writes.
  ///
  /// Native Android code (ContentProgressCoordinator, ContentManager, HesnMonitorService)
  /// writes quran_last_displayed_index and quran_content_index via `putLong()`.
  /// Flutter's SharedPreferences plugin maps `getInt()` to Android's `getInt()`,
  /// which throws ClassCastException for Long-typed values, returning null.
  /// This helper reads via the generic `get()` accessor which returns the raw
  /// Object? and handles both int and Long (mapped to int in Dart) transparently.
  static int? _getIntOrLong(String key) {
    if (_nativePrefs == null) return null;
    // Try getInt first (fast path for Flutter-written values)
    try {
      final asInt = _nativePrefs!.getInt(key);
      if (asInt != null) return asInt;
    } catch (_) {
      // getInt can throw if the underlying type is incompatible
    }
    // Fallback: read via generic get() which returns the raw value.
    // When native writes putLong(), the Flutter SharedPreferences plugin
    // reads it as a Dart int (Dart int is 64-bit, same as Java long).
    try {
      final raw = _nativePrefs!.get(key);
      if (raw is int) return raw;
      if (raw is double) return raw.round();
    } catch (_) {
      // Swallow — fall through to null
    }
    return null;
  }

  /// Calculate Surah and Ayah from global linear index (0-based) using the JSON index.
  /// Native uses ORDER BY id (id 1-based); 0-based index n = row at OFFSET n.
  static Future<Map<String, int>?> _getSurahAyahFromLinearIndexDb(
    int linearIndex,
  ) async {
    try {
      return await QuranIndexRepository().resolveVerseFromLinearIndex(linearIndex);
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] _getSurahAyahFromLinearIndexDb failed: $e',
        error: e,
      );
    }
    return null;
  }

  /// Calculate global 0-based linear index for a Surah/Ayah
  static int calculateGlobalIndex(int surah, int ayah) {
    int globalIndex = 0;
    for (final s in surahStaticData) {
      final id = s['id'] as int;
      final verses = s['verses'] as int;
      if (id < surah) {
        globalIndex += verses;
      } else {
        break;
      }
    }
    return globalIndex + (ayah - 1);
  }

  /// Calculate Surah and Ayah from global linear index (0-based)
  static Map<String, int> getSurahAyahFromLinearIndex(int linearIndex) {
    int remainingVerses = linearIndex;

    for (final s in surahStaticData) {
      final id = s['id'] as int;
      final verses = s['verses'] as int;

      if (remainingVerses < verses) {
        // Found the surah
        return {
          'surah': id,
          'ayah': remainingVerses + 1, // 0-based index -> 1-based ayah
          'page': s['page'] as int, // Approximate page (start of Surah)
        };
      }

      remainingVerses -= verses;
    }

    // Fallback if index is out of bounds (e.g. finished Quran)
    return {'surah': 1, 'ayah': 1, 'page': 1};
  }

  static Future<void> _syncManualLastReadToNative({
    required int surah,
    required int ayah,
    required int lastDisplayedIndex,
    required int nextPrefetchIndex,
  }) async {
    if (Platform.isAndroid) {
      try {
        const channel = MethodChannel('com.ahmed.app/monitor');
        await channel.invokeMethod<void>('set_manual_last_read', {
          'surah': surah,
          'ayah': ayah,
          'lastDisplayedIndex': lastDisplayedIndex,
          'nextPrefetchIndex': nextPrefetchIndex,
        });
        return;
      } catch (e) {
        ErrorHandler.logError(
          '[StorageService] set_manual_last_read channel failed: $e',
          error: e,
        );
      }
    }

    // Fallback for non-Android or channel failures.
    await _nativePrefs!.setInt(
      'quran_last_displayed_index',
      lastDisplayedIndex,
    );
    await _nativePrefs!.setInt('quran_content_index', nextPrefetchIndex);
    await clearScheduledContent();
  }

  /// Set last read from a verse (surah, ayah). Finds the chunk containing this verse,
  /// uses the chunk END to set last_displayed_index and prefetch_index.
  /// Per data-model: progress saved from chunk boundaries.
  static Future<void> setLastReadFromVerse({
    required int surah,
    required int ayah,
  }) async {
    _ensureInitialized();
    try {
      final chunk = await QuranIndexRepository().getChunk(surah, ayah);
      if (chunk == null) {
        if (kDebugMode) {
          print(
            '[StorageService] setLastReadFromVerse: No chunk for $surah:$ayah',
          );
        }
        return;
      }
      final endAyah = chunk.endAyahNum ?? ayah;
      // Chunks are usually same-surah; use chunk start surah for end (cross-surah rare)
      final endSurah = chunk.endSurahNum ?? chunk.surahId ?? surah;
      final globalIndex = calculateGlobalIndex(endSurah, endAyah);
      final nextPrefetchIndex = (globalIndex + 1) % 6236;

      await _syncManualLastReadToNative(
        surah: endSurah,
        ayah: endAyah,
        lastDisplayedIndex: globalIndex,
        nextPrefetchIndex: nextPrefetchIndex,
      );

      await _setInt(_keyLastReadSurah, endSurah);
      await _setInt(_keyLastReadAyah, endAyah);
      final pageMap =
          await _getSurahAyahFromLinearIndexDb(globalIndex) ??
          getSurahAyahFromLinearIndex(globalIndex);
      await _setInt(_keyLastReadPage, pageMap['page'] ?? 1);

      if (kDebugMode) {
        print(
          '[StorageService] setLastReadFromVerse: $surah:$ayah -> chunk end $endSurah:$endAyah '
          'index=$globalIndex prefetch=$nextPrefetchIndex',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] setLastReadFromVerse error: $e',
        error: e,
      );
    }
  }

  /// Save the last read position (manually set by user via bookmark)
  /// Also updates the global content index for the Android Overlay
  static Future<void> saveLastReadPosition({
    required int surah,
    required int ayah,
    required int page,
  }) async {
    _ensureInitialized();
    try {
      // 1. Save locally for Flutter navigation (Legacy/Cache)
      await _setInt(_keyLastReadSurah, surah);
      await _setInt(_keyLastReadAyah, ayah);
      await _setInt(_keyLastReadPage, page);

      // 2. Calculate global verse index for Native Overlay (0-based)
      final globalIndex = calculateGlobalIndex(surah, ayah);
      final nextPrefetchIndex =
          (globalIndex + 1) % 6236; // Wrap at total verses

      // 3. Sync authoritative cursor state to native coordinator.
      await _syncManualLastReadToNative(
        surah: surah,
        ayah: ayah,
        lastDisplayedIndex: globalIndex,
        nextPrefetchIndex: nextPrefetchIndex,
      );
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error saving last read position: $e',
        error: e,
      );
    }
  }

  /// Update ONLY the last displayed index (called by native overlay via MethodChannel or home refresh)
  static Future<void> updateLastDisplayedIndex(int index) async {
    _ensureInitialized();
    if (kDebugMode) {
      print('[StorageService] 📝 updateLastDisplayedIndex: $index');
    }
    await _nativePrefs?.setInt('quran_last_displayed_index', index);
  }

  /// Update ONLY the content (prefetch) index (called by ContentScheduler)
  static Future<void> updatePrefetchIndex(int index) async {
    _ensureInitialized();
    if (kDebugMode) {
      print('[StorageService] 📝 updatePrefetchIndex: $index');
    }
    await _nativePrefs?.setInt('quran_content_index', index);
  }

  /// Notify Android native monitor service that Quran position/content was
  /// updated and it should invalidate/prefetch fresh overlay content.
  static Future<void> notifyNativeQuranPositionUpdated() async {
    if (!Platform.isAndroid) return;
    try {
      const channel = MethodChannel('com.ahmed.app/monitor');
      await channel.invokeMethod<void>('notifyQuranPositionUpdated');
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] notifyNativeQuranPositionUpdated failed: $e',
        error: e,
      );
    }
  }

  /// Reload native SharedPreferences so Flutter sees values written by overlay/notification.
  /// Call before loading last read when you need the same position as overlay/notification.
  static Future<void> reloadNativePrefsForLastRead() async {
    if (_nativePrefs == null) return;
    try {
      if (kDebugMode) {
        print('[StorageService] 🔄 Reloading native SharedPreferences...');
      }
      await _nativePrefs!.reload();
      if (kDebugMode) {
        print('[StorageService] ✅ Native SharedPreferences reloaded.');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] reloadNativePrefsForLastRead failed: $e',
        error: e,
      );
    }
  }

  /// Load the last read position (cached - may be stale if native overlay/notification updated).
  static Future<Map<String, int>?> loadLastReadPosition() async {
    _ensureInitialized();
    try {
      // 1. Prefer "last displayed" (last ayah in chunk shown by overlay) so home matches overlay
      final lastDisplayedKey = 'quran_last_displayed_index';
      // Use _getIntOrLong to handle native Kotlin Long writes (putLong)
      // that are incompatible with Flutter's getInt().
      int? index = _getIntOrLong(lastDisplayedKey);

      if (kDebugMode) {
        print(
          '[StorageService] 🔍 Reading from SharedPreferences ($lastDisplayedKey): $index',
        );
      }
      // REMOVED: Fallback to content index removed to prevent drift when something is scheduled but not shown.
      // If last displayed is missing, we use Hive fallback below.
      if (index != null && index >= 0) {
        if (kDebugMode) {
          print(
            '[StorageService] loadLastReadPosition: index=$index (from key=$lastDisplayedKey)',
          );
        }
        // Use database-based reverse lookup to ensure consistency with native COUNT query
        final position =
            await _getSurahAyahFromLinearIndexDb(index) ??
            getSurahAyahFromLinearIndex(index);
        if (kDebugMode) {
          print(
            '[StorageService] loadLastReadPosition: index=$index → Surah ${position['surah']}:Ayah ${position['ayah']}',
          );
        }
        await _setInt(_keyLastReadSurah, position['surah']!);
        await _setInt(_keyLastReadAyah, position['ayah']!);
        await _setInt(_keyLastReadPage, position['page'] ?? 1);
        return position;
      }

      // 2. Fallback to Hive (Legacy or if native key missing)
      final surah = _getInt(_keyLastReadSurah);
      final ayah = _getInt(_keyLastReadAyah);
      final page = _getInt(_keyLastReadPage);

      if (surah == null || ayah == null || page == null) {
        return null;
      }

      return {'surah': surah, 'ayah': ayah, 'page': page};
    } catch (e) {
      ErrorHandler.logError(
        '[StorageService] Error loading last read position: $e',
        error: e,
      );
      return null;
    }
  }

  /// Get the current prefetch (content) index
  static int getQuranContentIndex() {
    _ensureInitialized();
    return _getIntOrLong('quran_content_index') ?? 0;
  }

  /// Load last read position after reloading native prefs (unified with overlay/notification).
  static Future<Map<String, int>?> loadLastReadPositionFresh() async {
    await reloadNativePrefsForLastRead();
    return loadLastReadPosition();
  }

  /// Read the last-read position from the local Hive cache only — no native reload.
  /// Used as a fallback when the fresh native lookup fails to resolve a valid chunk.
  static Map<String, int>? loadLastReadPositionCached() {
    _ensureInitialized();
    final surah = _getInt(_keyLastReadSurah);
    final ayah = _getInt(_keyLastReadAyah);
    final page = _getInt(_keyLastReadPage);
    if (surah == null || ayah == null || page == null) return null;
    return {'surah': surah, 'ayah': ayah, 'page': page};
  }

  // ================== Clear Data ==================

  /// Clear all stored data (for debugging/reset)
  /// This clears Hive boxes. SharedPreferences should be cleared separately.
  static Future<void> clearAll() async {
    _ensureInitialized();
    try {
      await _nativePrefs!.clear();
      // Also clear SharedPreferences (native bridge)
      if (_nativePrefs != null) {
        await _nativePrefs!.clear();
      }
      ErrorHandler.logInfo('StorageService: All data cleared');
    } catch (e) {
      ErrorHandler.logError(
        'StorageService: Error clearing all data',
        error: e,
      );
      rethrow;
    }
  }

  /// Get the last displayed Quran index (flutter.quran_last_displayed_index).
  /// Alias for getLastDisplayedQuranIndex() per spec.
  static int getLastDisplayedIndex() => getLastDisplayedQuranIndex();

  /// Get the last displayed Quran index (what was shown LAST)
  /// This is the "truth" for resuming reading.
  static int getLastDisplayedQuranIndex() {
    _ensureInitialized();
    return _getIntOrLong('quran_last_displayed_index') ?? 0;
  }

  /// Get the next Quran prefetch index (what WILL be shown next)
  /// Native code advances this when notifications are shown.
  static int getQuranPrefetchIndex() {
    _ensureInitialized();
    if (_nativePrefs != null) {
      // Read from flutter.quran_content_index which native advances.
      // Use _getIntOrLong to handle native Long writes.
      final value = _getIntOrLong('quran_content_index');
      if (kDebugMode) {
        print(
          '[StorageService] 🔍 getQuranPrefetchIndex: quran_content_index=$value',
        );
      }
      if (value != null) return value;
    }
    // Fallback: calculate from last displayed
    final fallback = getLastDisplayedQuranIndex() + 1;
    if (kDebugMode) {
      print(
        '[StorageService] ⚠️ getQuranPrefetchIndex: Using fallback=$fallback',
      );
    }
    return fallback;
  }
}
