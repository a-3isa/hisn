import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../models/adhkar_category.dart';
import '../data/adhkar_data.dart';
import 'database_service.dart';
import 'storage_service.dart';
import 'prayer_service.dart';
import '../utils/error_handler.dart';

/// AdhkarService handles all adhkar-related business logic.
///
/// Provides methods for fetching categories, individual adhkar,
/// managing counters, and tracking daily progress.
class AdhkarService with WidgetsBindingObserver {
  static final AdhkarService _instance = AdhkarService._internal();
  factory AdhkarService() => _instance;
  AdhkarService._internal();

  final DatabaseService _dbService = DatabaseService();

  /// Cache for categories
  List<AdhkarCategory>? _categoriesCache;

  /// Cache for adhkar by category
  final Map<int, List<AdhkarItem>> _adhkarCache = {};

  /// Adhkar counters (persisted daily)
  Map<String, int> _counters = {};

  /// Last reset date for counters
  DateTime? _lastResetDate;

  bool _isInitialized = false;

  // Re-entrancy guard: prevents concurrent initialize() calls from both the
  // background init chain (Tier 3) and AdhkarDetailScreen._loadAdhkar().
  Completer<void>? _initCompleter;

  /// Reset initialization state so initialize() can be retried.
  /// Call this ONLY from the user-triggered Retry path — never mid-session.
  void resetForRetry() {
    _initCompleter = null;
    _isInitialized = false;
  }

  /// Initialize the service
  Future<void> initialize() async {
    if (_isInitialized) return;

    // If another initialize() is already in-flight, wait on it.
    if (_initCompleter != null) {
      if (kDebugMode) {
        debugPrint('[AdhkarService] init already in progress, waiting...');
      }
      return _initCompleter!.future;
    }

    _initCompleter = Completer<void>();
    try {
      WidgetsBinding.instance.addObserver(this);
      await _loadCounters();
      await _checkResets();
      _isInitialized = true;
      _initCompleter!.complete();
      debugPrint('[AdhkarService] Initialized');
    } catch (e) {
      _initCompleter!.completeError(e);
      // DO NOT reset _initCompleter = null on failure.
      // Same pattern as StorageService/DatabaseService: retaining the
      // completer prevents concurrent re-initialization races.
      rethrow;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (kDebugMode) {
        debugPrint('[AdhkarService] App resumed, reloading counters...');
      }
      reloadCounters();
      _checkResets();
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
  }

  /// Access currently cached categories synchronously
  List<AdhkarCategory>? get cachedCategories => _categoriesCache;

  // Future to deduplicate loading calls
  Future<List<AdhkarCategory>>? _categoriesLoadingFuture;

  /// Get all adhkar categories
  Future<List<AdhkarCategory>> getCategories() async {
    if (_categoriesCache != null) {
      return _categoriesCache!;
    }

    // Return existing future if loading is in progress
    if (_categoriesLoadingFuture != null) {
      if (kDebugMode) {
        debugPrint('[AdhkarService] Joining existing Categories loading future');
      }
      return _categoriesLoadingFuture!;
    }

    _categoriesLoadingFuture = _loadCategoriesInternal();
    return _categoriesLoadingFuture!;
  }

  Future<List<AdhkarCategory>> _loadCategoriesInternal() async {
    try {
      // Use static data for instant loading
      final categories = adhkarCategoryNames.entries.map((entry) {
        return AdhkarCategory(
          id: entry.key,
          nameAr: entry.value['ar']!,
          nameEn: entry.value['en'],
          adhkarCount: 0, // Counts updated separately if needed
          sortOrder: entry.key,
          iconName: 'auto_awesome', // Default icon, can be refined
        );
      }).toList();

      _categoriesCache = categories;

      if (kDebugMode) {
        debugPrint(
          '[AdhkarService] Loaded ${categories.length} categories from static array',
        );
      }

      _categoriesLoadingFuture = null; // Clear future
      return _categoriesCache!;
    } catch (e) {
      ErrorHandler.logError(
        '[AdhkarService] Error loading categories: $e',
        error: e,
      );
      _categoriesLoadingFuture = null; // Clear future on error
      return [];
    }
  }

  /// Get categories for smart display (e.g. Home Screen widgets)
  ///
  /// Logic:
  /// - Morning (Fajr -> Dhuhr) OR Evening (Asr -> Maghrib): Returns Category 1 (Morning & Evening Adhkar)
  /// - All other times: Returns Favorites (virtual category ID -1)
  Future<List<AdhkarCategory>> getSmartCategories() async {
    final prayerService = PrayerService();
    final prayerTimes = await prayerService.getTodayPrayerTimes();
    final now = DateTime.now();

    int? targetCategoryId;

    if (prayerTimes != null) {
      // Morning: Fajr -> Dhuhr
      if (now.isAfter(prayerTimes.fajr) && now.isBefore(prayerTimes.dhuhr)) {
        targetCategoryId = 1; // Morning Adhkar
      }
      // Evening: Asr -> Maghrib
      else if (now.isAfter(prayerTimes.asr) &&
          now.isBefore(prayerTimes.maghrib)) {
        targetCategoryId = 2; // Evening Adhkar
      }
    }

    if (targetCategoryId != null) {
      try {
        final all = await getCategories();
        final targetCategory = all.firstWhere(
          (c) => c.id == targetCategoryId,
          orElse: () => all.first,
        );
        return [targetCategory];
      } catch (_) {
        // Fallback if something goes wrong
      }
    }

    // Default / Fallback: Favorites
    return [
      const AdhkarCategory(
        id: -1,
        nameAr: 'المفضلات',
        nameEn: 'Favorites',
        iconName: 'favorite',
        adhkarCount: 0,
      ),
    ];
  }

  Future<List<AdhkarItem>> getFavoriteAdhkar() async {
    try {
      return await _dbService.getFavoriteAdhkar();
    } catch (e) {
      ErrorHandler.logError(
        '[AdhkarService] Error loading favorites: $e',
        error: e,
      );
      return [];
    }
  }

  /// Get adhkar for a specific category
  Future<List<AdhkarItem>> getAdhkarForCategory(int categoryId) async {
    if (_adhkarCache.containsKey(categoryId)) {
      return _adhkarCache[categoryId]!;
    }

    // Special handling for Favorites (Virtual Category -1)
    if (categoryId == -1) {
      try {
        final favorites = await _dbService.getFavoriteAdhkar();
        // Favorites are not cached by ID in _adhkarCache to ensure freshness
        // or we could cache them but we need to invalidate often.
        // For now, let's not cache favorites in the main persistent map
        // as they change on user interaction.
        return favorites;
      } catch (e) {
        ErrorHandler.logError(
          '[AdhkarService] Error loading favorites: $e',
          error: e,
        );
        return [];
      }
    }

    try {
      final adhkar = await _dbService.getAdhkarByCategory(categoryId);

      // Apply saved counters
      for (final item in adhkar) {
        final savedCount = _counters[item.id];
        if (savedCount != null) {
          item.currentCount = savedCount;
        }
      }

      _adhkarCache[categoryId] = adhkar;
      if (kDebugMode) {
        debugPrint(
          '[AdhkarService] Loaded ${adhkar.length} adhkar for category $categoryId',
        );
      }
      return adhkar;
    } catch (e) {
      ErrorHandler.logError(
        '[AdhkarService] Error loading adhkar: $e',
        error: e,
      );
      return [];
    }
  }

  /// Get adhkar by category name (fallback)
  Future<List<AdhkarItem>> getAdhkarForCategoryName(String categoryName) async {
    try {
      final adhkar = await _dbService.getAdhkarByCategoryName(categoryName);

      // Apply saved counters
      for (final item in adhkar) {
        final savedCount = _counters[item.id];
        if (savedCount != null) {
          item.currentCount = savedCount;
        }
      }

      return adhkar;
    } catch (e) {
      ErrorHandler.logError(
        '[AdhkarService] Error loading adhkar by name: $e',
        error: e,
      );
      return [];
    }
  }

  /// Search adhkar
  Future<List<AdhkarItem>> searchAdhkar(String query) async {
    if (query.isEmpty) return [];

    try {
      return await _dbService.searchAdhkar(query);
    } catch (e) {
      ErrorHandler.logError(
        '[AdhkarService] Error searching adhkar: $e',
        error: e,
      );
      return [];
    }
  }

  /// Increment counter for an adhkar
  Future<void> incrementCounter(AdhkarItem adhkar) async {
    adhkar.increment();
    _counters[adhkar.id] = adhkar.currentCount;
    await _saveCounters();
  }

  /// Reset counter for a specific adhkar
  Future<void> resetCounter(AdhkarItem adhkar) async {
    adhkar.reset();
    _counters.remove(adhkar.id);
    await _saveCounters();
  }

  String? _dailyCheckNameForCategory(int categoryId) {
    switch (categoryId) {
      case 1:
        return StorageService.dailyCheckMorningAdhkar;
      case 2:
        return StorageService.dailyCheckEveningAdhkar;
      default:
        return null;
    }
  }

  /// Sync completion status for morning/evening adhkar categories to
  /// SharedPreferences so native overlay and Flutter badges stay in sync.
  Future<void> syncDailyCheckCompletionForCategory({
    required int categoryId,
    required List<AdhkarItem> items,
    DateTime? now,
  }) async {
    final checkName = _dailyCheckNameForCategory(categoryId);
    if (checkName == null || items.isEmpty) {
      return;
    }

    final allComplete = items.every((item) => item.isComplete);
    if (!allComplete) {
      return;
    }

    final targetDate = now ?? DateTime.now();
    final isAlreadyCompleted = await StorageService.isDailyCheckCompletedNative(
      checkName: checkName,
      date: targetDate,
      forceReload: false,
    );
    if (isAlreadyCompleted) {
      return;
    }

    await StorageService.markDailyCheckCompletedForNative(
      checkName: checkName,
      date: targetDate,
    );

    if (kDebugMode) {
      debugPrint(
        '[AdhkarService] Synced daily completion for category $categoryId ($checkName)',
      );
    }
  }

  /// Reset all counters (daily reset)
  Future<void> resetAllCounters() async {
    _counters.clear();
    _lastResetDate = DateTime.now();

    // Reset cached adhkar counters
    for (final adhkarList in _adhkarCache.values) {
      for (final adhkar in adhkarList) {
        adhkar.reset();
      }
    }

    await _saveCounters();
    if (kDebugMode) {
      debugPrint('[AdhkarService] All counters reset');
    }
  }

  /// Get overall progress for today
  double getOverallProgress() {
    if (_adhkarCache.isEmpty) return 0.0;

    int totalCompleted = 0;
    int totalItems = 0;

    for (final adhkarList in _adhkarCache.values) {
      for (final adhkar in adhkarList) {
        if (adhkar.isComplete) {
          totalCompleted++;
        }
        totalItems++;
      }
    }

    return totalItems > 0 ? totalCompleted / totalItems : 0.0;
  }

  /// Get progress for a specific category
  double getCategoryProgress(int categoryId) {
    final adhkarList = _adhkarCache[categoryId];
    if (adhkarList == null || adhkarList.isEmpty) return 0.0;

    int completed = 0;
    for (final adhkar in adhkarList) {
      if (adhkar.isComplete) completed++;
    }

    return completed / adhkarList.length;
  }

  /// Load counters from storage
  Future<void> _loadCounters() async {
    try {
      _counters = StorageService.loadAdhkarCounters();
      _lastResetDate = StorageService.getAdhkarLastResetDate();
      if (kDebugMode) {
        debugPrint('[AdhkarService] Loaded ${_counters.length} saved counters');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[AdhkarService] Error loading counters: $e',
        error: e,
      );
      _counters = {};
    }
  }

  /// Save counters to storage
  Future<void> _saveCounters() async {
    try {
      await StorageService.saveAdhkarCounters(_counters);
      await StorageService.saveAdhkarLastResetDate(
        _lastResetDate ?? DateTime.now(),
      );
    } catch (e) {
      ErrorHandler.logError(
        '[AdhkarService] Error saving counters: $e',
        error: e,
      );
    }
  }

  /// Check if we need to reset counters (new day or after Fajr/Asr)
  Future<void> _checkResets() async {
    final now = DateTime.now();

    // 1. Daily Reset Check
    if (_lastResetDate == null) {
      _lastResetDate = now;
      await _saveCounters(); // Ensure we save the initial reset date
      return;
    }

    final lastDate = _lastResetDate!;

    // Reset if it's a new day
    if (now.day != lastDate.day ||
        now.month != lastDate.month ||
        now.year != lastDate.year) {
      if (kDebugMode) {
        debugPrint('[AdhkarService] Resetting counters: New Day');
      }
      await resetAllCounters();
      return;
    }

    // 2. Prayer-based Reset Check (Fajr & Asr)
    try {
      // We rely on PrayerService to get today's times
      // Note: This relies on PrayerService being usable.
      // If PrayerService isn't initialized or settings are disabled, this might return null.
      final prayerService = PrayerService();
      final prayerTimes = await prayerService.getTodayPrayerTimes();

      if (prayerTimes != null) {
        // Check Fajr Reset
        // If now is after Fajr AND last reset was before Fajr
        if (now.isAfter(prayerTimes.fajr) &&
            lastDate.isBefore(prayerTimes.fajr)) {
          if (kDebugMode) {
            debugPrint('[AdhkarService] Resetting counters: After Fajr');
          }
          await resetAllCounters();
          return;
        }

        // Check Asr Reset
        // If now is after Asr AND last reset was before Asr
        if (now.isAfter(prayerTimes.asr) &&
            lastDate.isBefore(prayerTimes.asr)) {
          if (kDebugMode) {
            debugPrint('[AdhkarService] Resetting counters: After Asr');
          }
          await resetAllCounters();
          return;
        }
      }
    } catch (e) {
      // Fail silently for prayer reset logic to avoid disrupting app flow
      ErrorHandler.logError(
        '[AdhkarService] Error checking prayer resets: $e',
        error: e,
      );
    }
  }

  /// Clear all caches
  void clearCache() {
    _categoriesCache = null;
    _adhkarCache.clear();
  }

  /// Reload counters (e.g. when returning from background)
  Future<void> reloadCounters() async {
    await _loadCounters();
    // Update cached adhkar items
    for (final adhkarList in _adhkarCache.values) {
      for (final item in adhkarList) {
        final savedCount = _counters[item.id];
        if (savedCount != null) {
          item.currentCount = savedCount;
        }
      }
    }
    if (kDebugMode) {
      debugPrint('[AdhkarService] Counters reloaded from storage');
    }
  }
}
