import 'dart:async';
import 'dart:io';
// NOTE: StorageService import is for reusing its SharedPreferences instance
// to avoid the deadlock described below in _getPrefs().
import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/quran_pages.dart';
import 'storage_service.dart' show StorageService;
import '../models/adhkar_category.dart';
import '../models/content_item.dart';
import '../models/quran_verse.dart';
import '../models/surah_info.dart';
import '../data/surah_static_data.dart';
import '../utils/error_handler.dart';

/// LRU Cache implementation using LinkedHashMap
class LruCache<K, V> {
  final int maxSize;
  final LinkedHashMap<K, V> _cache = LinkedHashMap<K, V>();

  // Cache statistics
  int _hits = 0;
  int _misses = 0;

  LruCache(this.maxSize);

  V? get(K key) {
    if (_cache.containsKey(key)) {
      // Move to end (most recently used)
      final value = _cache.remove(key) as V;
      _cache[key] = value;
      _hits++;
      return value;
    }
    _misses++;
    return null;
  }

  void put(K key, V value) {
    if (_cache.containsKey(key)) {
      _cache.remove(key);
    } else if (_cache.length >= maxSize) {
      // Remove oldest entry (first key)
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = value;
  }

  bool containsKey(K key) => _cache.containsKey(key);

  void clear() {
    _cache.clear();
    _hits = 0;
    _misses = 0;
  }

  /// Trim cache to target size (for memory pressure)
  void trimToSize(int targetSize) {
    while (_cache.length > targetSize) {
      _cache.remove(_cache.keys.first);
    }
  }

  /// Evict oldest entries if over limit
  void evictOldest(int count) {
    for (int i = 0; i < count && _cache.isNotEmpty; i++) {
      _cache.remove(_cache.keys.first);
    }
  }

  int get length => _cache.length;
  int get hits => _hits;
  int get misses => _misses;
  double get hitRate => (_hits + _misses) > 0 ? _hits / (_hits + _misses) : 0.0;
}

/// DatabaseService manages SQLite database operations for Quran and Adhkar content.
///
/// **Purpose:**
/// Provides efficient access to Quran verses and Hisnul Muslim adhkar content
/// with caching and performance optimizations.
///
/// **Architecture:**
/// - Singleton pattern ensures single database connection
/// - Lazy initialization: Databases loaded on first access
/// - LRU caches for frequently accessed queries
/// - Parallel initialization for faster startup
///
/// **Databases:**
/// - Quran database: Contains all Quran verses with page, surah, and ayah info
/// - Hisn database: Contains adhkar categories and items
///
/// **Performance Optimizations:**
/// - LRU caches for pages (50), surahs (20), categories (20)
/// - Static cache for surah list (never changes)
/// - Lazy loading: Only load what's needed
/// - Cache trimming on memory pressure
/// - Non-essential cache clearing on app pause
///
/// **Memory Management:**
/// - `clearNonEssentialCaches()`: Clears page, surah, and category caches
/// - `trimCaches()`: Reduces cache sizes by half
/// - Keeps surah list cache (small and critical)
///
/// **Error Handling:**
/// - All errors logged via ErrorHandler
/// - Graceful fallbacks for missing data
/// - Retry mechanism for initialization failures
@lazySingleton
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  // Compiled Regex for text cleaning
  final RegExp _verseCleaningRegex = RegExp(
    r'[\s\uFD3F\uFD3E0-9٠-٩\(\)\[\]]+$',
  );

  /// Clean verse text by removing trailing numbers/brackets
  String _cleanVerseText(String text) {
    return text.replaceAll(_verseCleaningRegex, '').trim();
  }

  // Future futures for database initialization (prevents race conditions)
  Future<Database>? _quranDbFuture;
  Future<Database>? _hisnDbFuture;

  // Re-entrancy guard: prevents overlapping initialize() calls from creating
  // parallel SharedPreferences / asset-copy work.
  Completer<void>? _initCompleter;
  bool _initialized = false;

  // Flag to track if page column exists (checked once during init)
  bool? _hasPageColumn;

  // LRU Caches for query results
  // Cache sizes: 50 pages for verses (covers typical reading session), 20 surahs, 20 categories
  // These limits help manage memory usage
  final LruCache<int, List<QuranVerse>> _versesPageCache = LruCache(50);
  final LruCache<int, List<ContentItem>> _versesSurahCache = LruCache(20);
  final LruCache<int, List<AdhkarItem>> _adhkarCategoryCache = LruCache(20);

  /// Clear non-essential caches (for memory pressure)
  /// Keeps surah list cache as it's small and frequently accessed
  void clearNonEssentialCaches() {
    _versesPageCache.clear();
    _versesSurahCache.clear();
    _adhkarCategoryCache.clear();
    // Note: _cachedSurahs is kept as it's small and critical
  }

  /// Trim caches to reduce memory usage
  void trimCaches() {
    _versesPageCache.trimToSize(25); // Reduce to half
    _versesSurahCache.trimToSize(10);
    _adhkarCategoryCache.trimToSize(10);
  }

  /// Helper to convert English digits to Arabic numerals
  String _toArabicDigits(int number) {
    const english = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

    String result = number.toString();
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(english[i], arabic[i]);
    }
    return result;
  }

  // Static cache for Surah list (never changes, so cache permanently)
  static List<SurahInfo>? _cachedSurahs;

  /// Get Quran database (lazy loaded, singleton future)
  Future<Database> get quranDatabase {
    _quranDbFuture ??= _initDatabase('Quraan.sqlite');
    return _quranDbFuture!;
  }

  /// Get Hisn database (lazy loaded, singleton future)
  Future<Database> get hisnDatabase {
    _hisnDbFuture ??= _initDatabase('hisnul_muslim.sqlite');
    return _hisnDbFuture!;
  }

  /// Ensure only the Hisn database is ready.
  /// Use this instead of initialize() when Quran DB is not needed (e.g. adhkar screens).
  Future<void> ensureHisnReady() => hisnDatabase;

  /// Reset only the Hisn database future so ensureHisnReady() retries from scratch.
  /// Does NOT touch the Quran database or the global initialized flag.
  void resetHisnDatabase() {
    _hisnDbFuture = null;
  }

  /// Wait for initialization to complete
  /// Only needed if you want to ensure BOTH are ready,
  /// otherwise just accessing quranDatabase/hisnDatabase is sufficient.
  Future<void> waitForInitialization() async {
    try {
      await Future.wait([quranDatabase, hisnDatabase]);
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'DatabaseService: waitForInitialization failed',
          error: e,
        );
      }
      rethrow;
    }
  }

  /// Ensure both databases are initialized and copied from assets if needed
  /// Uses parallel initialization for faster startup.
  ///
  /// Protected by a Completer guard so concurrent callers (e.g. background
  /// init + AdhkarDetailScreen) wait on the same Future instead of racing.
  Future<void> initialize() async {
    if (_initialized) return;

    // If another initialize() is already in-flight, piggyback on it.
    if (_initCompleter != null) {
      if (kDebugMode) {
        debugPrint(
          '[DatabaseService] initialize already in progress, waiting...',
        );
      }
      return _initCompleter!.future;
    }

    _initCompleter = Completer<void>();
    final stopwatch = Stopwatch()..start();
    try {
      debugPrint(
        '[${DateTime.now()}] [DatabaseService] Starting initialization...',
      );

      // Initialize both databases in parallel
      await Future.wait([quranDatabase, hisnDatabase]);

      // Check if page column exists (one-time check on quran DB)
      await _checkPageColumn();

      // Defer index verification to avoid blocking startup (debug only)
      if (kDebugMode) {
        Future.delayed(const Duration(seconds: 1), () => _verifyIndexes());
      }

      _initialized = true;
      _initCompleter!.complete();

      debugPrint(
        '[${DateTime.now()}] [DatabaseService] ✓ Initialization complete in ${stopwatch.elapsedMilliseconds}ms',
      );
    } catch (e) {
      _initCompleter!.completeError(e);
      debugPrint(
        '[${DateTime.now()}] [DatabaseService] ❌ Initialization failed (Completer state retained): $e',
      );
      rethrow;
    }
  }

  /// Reset initialization state to allow retrying
  /// Call this when the user taps "Retry" after a failure
  void retryInitialization() {
    debugPrint(
      '[${DateTime.now()}] [DatabaseService] 🔄 Retrying initialization...',
    );
    _quranDbFuture = null;
    _hisnDbFuture = null;
    _hasPageColumn = null;
    _initialized = false;
    _initCompleter = null;
    // Clearing caches is also a good idea on retry
    clearCache();
  }

  /// Check if page column exists in Quran database
  Future<void> _checkPageColumn() async {
    if (_hasPageColumn != null) return;

    final db = await quranDatabase;
    try {
      final columns = await db.rawQuery('PRAGMA table_info(`ALL`)');
      _hasPageColumn = columns.any((col) => col['name'] == 'page');
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'DatabaseService: Page column exists: $_hasPageColumn',
        );
      }
      if (!_hasPageColumn!) {
        print(
          '[DatabaseService] ⚠️ WARNING: page column missing! '
          'Run tools/add_page_column.py to optimize performance.',
        );
      }
    } catch (e) {
      _hasPageColumn = false;
      if (kDebugMode) {
        ErrorHandler.logError(
          'DatabaseService: Error checking page column',
          error: e,
        );
      }
    }
  }

  /// Verify that indexes exist in databases (debug mode only)
  Future<void> _verifyIndexes() async {
    try {
      final db = await quranDatabase;
      final indexes = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='ALL'",
      );
      final indexNames = indexes.map((i) => i['name']).toList();

      final expectedIndexes = ['idx_page', 'idx_sura', 'idx_sura_aya'];
      for (final idx in expectedIndexes) {
        if (!indexNames.contains(idx)) {
          ErrorHandler.logWarning('DatabaseService: Missing index: $idx');
        }
      }

      ErrorHandler.logInfo('DatabaseService: Indexes found: $indexNames');
    } catch (e) {
      ErrorHandler.logError(
        'DatabaseService: Error verifying indexes',
        error: e,
      );
    }
  }

  /// Set the last read index for the overlay
  /// Calculates the 0-based linear index of the verse in the entire Quran
  Future<void> setLastReadIndex(int surahNumber, int ayahNumber) async {
    final db = await quranDatabase;
    try {
      // Calculate 0-based index of this verse in the entire Quran
      // Count verses in previous surahs + verses in current surah before this ayah
      // This matches the linear index used by the overlay
      // Note: 'ALL' table has SURA_num and AYA_num
      // Query: SELECT COUNT(*) FROM `ALL` WHERE SURA_num < ? OR (SURA_num = ? AND AYA_num < ?)

      final count = Sqflite.firstIntValue(
        await db.rawQuery(
          '''
        SELECT COUNT(*) FROM `ALL` 
        WHERE SURA_num < ? OR (SURA_num = ? AND AYA_num < ?)
      ''',
          [surahNumber, surahNumber, ayahNumber],
        ),
      );

      if (count != null) {
        final prefs = await _getPrefs();
        // The overlay reads 'flutter.quran_content_index' because SharedPreferences (Android) prefix keys with "flutter."
        // We use 'quran_content_index' here which results in 'flutter.quran_content_index' in the XML.
        await prefs.setInt('quran_content_index', count);
        ErrorHandler.logInfo(
          'DatabaseService: Saved last read index: $count (Surah $surahNumber, Ayah $ayahNumber)',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        'DatabaseService: Error setting last read index',
        error: e,
      );
    }
  }

  /// Get SharedPreferences without triggering a new getInstance() call.
  ///
  /// CRITICAL FIX: Previously, _initDatabase called
  /// SharedPreferences.getInstance() directly for EACH database file.
  /// Since DatabaseService.initialize() runs in parallel with
  /// StorageService.init() (both in Tier 1/2 of background init), AND
  /// _initDatabase is called TWICE in parallel (Quraan.sqlite +
  /// hisnul_muslim.sqlite), we had up to 3 concurrent
  /// SharedPreferences.getInstance() calls fighting for the native
  /// file lock — the EXACT deadlock that caused the splash freeze.
  ///
  /// The fix: reuse StorageService's already-initialized instance.
  /// If StorageService hasn't initialized yet (shouldn't happen since
  /// it's Tier 1), fall back to SharedPreferences.getInstance() with
  /// a timeout.
  Future<SharedPreferences> _getPrefs() async {
    // Prefer StorageService's cached instance (no native round-trip)
    final cached = StorageService.prefsInstance;
    if (cached != null) return cached;

    // Fallback: get our own instance with timeout protection
    return SharedPreferences.getInstance().timeout(
      const Duration(seconds: 8),
    );
  }

  Future<Database> _initDatabase(String fileName) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, fileName);
    final prefs = await _getPrefs();

    // Version key for this specific database file
    // We bump this version if we update the asset and want to force a copy
    const int currentDbVersion = 3;
    final String versionKey = 'db_version_$fileName';
    final int savedVersion = prefs.getInt(versionKey) ?? 0;

    // Check if database exists
    bool exists = await databaseExists(path);
    bool shouldCopy = !exists || savedVersion < currentDbVersion;

    // For Quraan.sqlite, we historically had a schema check.
    // If we are on the current version, we can skip the expensive schema check.
    if (!shouldCopy &&
        exists &&
        fileName == 'Quraan.sqlite' &&
        savedVersion == 0) {
      // Legacy check: only do this if we haven't stamped with a version yet
      try {
        final db = await openDatabase(path, readOnly: true);
        try {
          final columns = await db.rawQuery('PRAGMA table_info(`ALL`)');
          final hasTafseer = columns.any(
            (col) => col['name'] == 'muyasser_text',
          );
          if (!hasTafseer) {
            if (kDebugMode) {
              print(
                '[DatabaseService] Missing tafseer column in $fileName. Forcing update.',
              );
            }
            shouldCopy = true;
          }
        } finally {
          await db.close();
        }
      } catch (e) {
        ErrorHandler.logError(
          '[DatabaseService] Error checking schema: $e. Forcing update.',
          error: e,
        );
        shouldCopy = true;
      }
    }

    if (shouldCopy) {
      if (kDebugMode) {
        print(
          '[DatabaseService] Creating/Updating copy of $fileName from assets',
        );
      }

      // Make sure the parent directory exists
      try {
        await Directory(dirname(path)).create(recursive: true);
      } catch (_) {}

      // Delete existing file if any (to ensure clean copy)
      if (exists) {
        try {
          await File(path).delete();
        } catch (_) {}
      }

      // Copy from assets
      final data = await rootBundle.load('assets/content/$fileName');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );

      await File(path).writeAsBytes(bytes, flush: true);

      // After copying, run migration to ensure indexes exist
      await _runMigration(path, fileName);

      // Update version stamp
      await prefs.setInt(versionKey, currentDbVersion);
    } else {
      // Database exists and is valid - run migration once if needed
      await _runMigrationIfNeeded(path, fileName);
    }

    return await openDatabase(path, readOnly: true);
  }

  /// Run migration to create indexes on a newly copied database
  Future<void> _runMigration(String path, String fileName) async {
    ErrorHandler.logInfo('[DB] Running migration for $fileName');

    // Open in write mode to create indexes
    final db = await openDatabase(path, readOnly: false);
    try {
      if (fileName == 'Quraan.sqlite') {
        await _createQuranIndexes(db);
      } else if (fileName == 'hisnul_muslim.sqlite') {
        await _createHisnIndexes(db);
      }
    } finally {
      await db.close();
    }
  }

  /// Run migration only if indexes are missing (for existing databases)
  Future<void> _runMigrationIfNeeded(String path, String fileName) async {
    // Use a simple in-memory flag check (will run once per app session at most)
    if (_migrationCompleted.contains(fileName)) return;

    // Open temporarily to check if indexes exist
    final db = await openDatabase(path, readOnly: true);
    try {
      bool needsMigration = false;

      if (fileName == 'Quraan.sqlite') {
        final indexes = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='ALL'",
        );
        final indexNames = indexes.map((i) => i['name']).toSet();
        needsMigration =
            !indexNames.contains('idx_page') ||
            !indexNames.contains('idx_sura') ||
            !indexNames.contains('idx_sura_aya');
      } else if (fileName == 'hisnul_muslim.sqlite') {
        final indexes = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='adhkar'",
        );
        final indexNames = indexes.map((i) => i['name']).toSet();
        needsMigration = !indexNames.contains('idx_category');
      }

      await db.close();

      if (needsMigration) {
        ErrorHandler.logInfo('[DB] Indexes missing, migrating $fileName');
        await _runMigration(path, fileName);
      }

      _migrationCompleted.add(fileName);
    } catch (e) {
      await db.close();
      ErrorHandler.logError(
        '[DatabaseService] Error checking migration status: $e',
        error: e,
      );
    }
  }

  /// Create indexes for Quran database
  Future<void> _createQuranIndexes(Database db) async {
    try {
      // Index on page column (for getVersesForPage)
      await db.execute('CREATE INDEX IF NOT EXISTS idx_page ON `ALL`(page)');
      if (kDebugMode) print('[DatabaseService] Created idx_page');

      // Index on SURA_num (for getVersesForSurah)
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_sura ON `ALL`(SURA_num)',
      );
      if (kDebugMode) print('[DatabaseService] Created idx_sura');

      // Composite index for fallback queries
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_sura_aya ON `ALL`(SURA_num, AYA_num)',
      );
      if (kDebugMode) print('[DatabaseService] Created idx_sura_aya');
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error creating Quran indexes: $e',
        error: e,
      );
    }
  }

  /// Create indexes for Hisnul Muslim database
  Future<void> _createHisnIndexes(Database db) async {
    try {
      // Index on category_id in adhkar table
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_category ON adhkar(category_id)',
      );
      if (kDebugMode) print('[DatabaseService] Created idx_category');
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error creating Hisn indexes: $e',
        error: e,
      );
    }
  }

  // Track which databases have been migrated this session
  static final Set<String> _migrationCompleted = {};

  /// Access currently cached surahs synchronously
  List<SurahInfo>? get cachedSurahs => _cachedSurahs;

  // Future to deduplicate getSurahs calls
  Future<List<SurahInfo>>? _surahsLoadingFuture;

  /// Get all Surahs (hybrid approach: static metadata + DB structure)
  /// OPTIMIZATION: Results are cached permanently since Surah metadata never changes
  Future<List<SurahInfo>> getSurahs() async {
    // Return cached result if available
    if (_cachedSurahs != null) {
      if (kDebugMode) {
        print('[DatabaseService] Cache HIT for Surah list');
      }
      return _cachedSurahs!;
    }

    // Return existing future if loading is in progress
    if (_surahsLoadingFuture != null) {
      if (kDebugMode) {
        print('[DatabaseService] Joining existing Surah loading future');
      }
      return _surahsLoadingFuture!;
    }

    // Start loading
    _surahsLoadingFuture = _loadSurahsInternal();
    return _surahsLoadingFuture!;
  }

  Future<List<SurahInfo>> _loadSurahsInternal() async {
    final db = await quranDatabase;
    List<SurahInfo> surahs = [];

    try {
      // 1. Get raw structure from DB to verify counts and pages
      // Query stats per surah: count verses, min page
      final List<Map<String, dynamic>> dbStats = await db.rawQuery('''
        SELECT 
          SURA_num, 
          MIN(page) as start_page, 
          COUNT(*) as verse_count 
        FROM `ALL` 
        GROUP BY SURA_num 
        ORDER BY SURA_num ASC
      ''');

      final Map<int, Map<String, dynamic>> dbMap = {
        for (var s in dbStats) s['SURA_num'] as int: s,
      };

      // 2. Merge with static metadata
      for (var staticSurah in surahStaticData) {
        final id = staticSurah['id'] as int;

        // Use DB values if available, otherwise static fallback
        int verseCount = staticSurah['verses'] as int;
        int startPage = staticSurah['page'] as int;

        if (dbMap.containsKey(id)) {
          final dbData = dbMap[id]!;
          if (dbData['verse_count'] != null) {
            verseCount = dbData['verse_count'] as int;
          }
          if (dbData['start_page'] != null) {
            startPage = dbData['start_page'] as int;
          }
        }

        surahs.add(
          SurahInfo(
            id: id,
            nameAr: staticSurah['nameAr'] as String,
            nameEn: staticSurah['nameEn'] as String,
            verseCount: verseCount,
            type: staticSurah['type'] as String,
            startPage: startPage,
          ),
        );
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          '[DatabaseService] Error loading Surahs from DB: $e',
          error: e,
        );
        print('[DatabaseService] Falling back to pure static data');
      }

      // Fallback to purely static data if DB fails
      surahs = surahStaticData
          .map(
            (data) => SurahInfo(
              id: data['id'] as int,
              nameAr: data['nameAr'] as String,
              nameEn: data['nameEn'] as String,
              verseCount: data['verses'] as int,
              type: data['type'] as String,
              startPage: data['page'] as int,
            ),
          )
          .toList();
    }

    // Cache the result permanently
    _cachedSurahs = surahs;
    _surahsLoadingFuture = null; // Clear future ref

    if (kDebugMode) {
      print('[DatabaseService] Cached ${surahs.length} Surahs');
    }

    return surahs;
  }

  /// Get SurahInfo by ID. Uses cached surah list when available to avoid DB query.
  /// Falls back to static data, then DB query if cache is not loaded.
  Future<SurahInfo?> getSurahInfo(int surahId) async {
    // Prefer cached surah list if available (faster and consistent with getSurahs)
    if (_cachedSurahs != null) {
      try {
        final surah = _cachedSurahs!.firstWhere(
          (s) => s.id == surahId,
          orElse: () => throw StateError('Surah $surahId not found'),
        );
        return surah;
      } catch (e) {
        // If not found in cache, fall through to static data
        if (kDebugMode) {
          print(
            '[DatabaseService] Surah $surahId not in cache, using static data',
          );
        }
      }
    }

    // Fallback to static data (no DB dependency)
    try {
      final staticSurah = surahStaticData.firstWhere(
        (data) => data['id'] == surahId,
      );
      return SurahInfo(
        id: staticSurah['id'] as int,
        nameAr: staticSurah['nameAr'] as String,
        nameEn: staticSurah['nameEn'] as String,
        verseCount: staticSurah['verses'] as int,
        type: staticSurah['type'] as String,
        startPage: staticSurah['page'] as int,
      );
    } catch (e) {
      // If not found in static data, try loading from DB (for page/verse count accuracy)
      if (kDebugMode) {
        print(
          '[DatabaseService] Surah $surahId not in static data, querying DB',
        );
      }
      final list = await getSurahs();
      for (final s in list) {
        if (s.id == surahId) return s;
      }
    }
    return null;
  }

  /// Get the page number for a specific ayah
  Future<int> getPageForAyah(int surahNumber, int ayahNumber) async {
    final db = await quranDatabase;

    // 1. Try to query strictly using sura and aya columns
    // Ensure _hasPageColumn is checked before use
    if (_hasPageColumn == true) {
      // Explicitly check for true
      final result = await db.query(
        '`ALL`', // Use `ALL` as the table name
        columns: ['page'],
        where: 'SURA_num = ? AND AYA_num = ?', // Use correct column names
        whereArgs: [surahNumber, ayahNumber],
        limit: 1,
      );
      if (result.isNotEmpty && result.first['page'] != null) {
        return result.first['page'] as int;
      }
    }

    // 2. Fallback: Estimate or use default mapping if needed
    // For now, if no page column or not found, return a safe default (e.g. 1 or surah start)
    // But since we migrated to ensure 'page' column, we should be good.
    // If specific ayah not found, find start of surah
    final startResult = await db.query(
      '`ALL`', // Use `ALL` as the table name
      columns: ['page'],
      where: 'SURA_num = ?', // Use correct column name
      whereArgs: [surahNumber],
      orderBy: 'AYA_num ASC', // Use correct column name
      limit: 1,
    );
    if (startResult.isNotEmpty && startResult.first['page'] != null) {
      return startResult.first['page'] as int;
    }

    return 1; // Fallback to Al-Fatiha
  }

  /// Get all verses for a specific Surah (with caching)
  Future<List<ContentItem>> getVersesForSurah(int surahId) async {
    // Check cache first
    final cached = _versesSurahCache.get(surahId);
    if (cached != null) {
      if (kDebugMode) {
        print('[DatabaseService] Cache HIT for surah $surahId');
      }
      return cached;
    }

    final stopwatch = Stopwatch()..start();
    final db = await quranDatabase;
    try {
      // lazily check page column if needed
      if (_hasPageColumn == null) {
        await _checkPageColumn();
      }

      final columns = ['id', 'SURA_num', 'AYA_num', 'AYA'];
      if (_hasPageColumn == true) {
        columns.add('page');
      }

      final List<Map<String, dynamic>> maps = await db.query(
        '`ALL`',
        columns: columns,
        where: 'SURA_num = ?',
        whereArgs: [surahId],
        orderBy: 'AYA_num ASC',
      );

      final result = List.generate(maps.length, (i) {
        return ContentItem(
          id: 'quran_${surahId}_${maps[i]['AYA_num']}',
          type: 'quran',
          category: 'general',
          arabic: _cleanVerseText(maps[i]['AYA'] as String),
          reference: 'Surah $surahId:${maps[i]['AYA_num']}',
          source: 'Noble Quran',
          length: 'medium',
          tone: 'peaceful',
          ayahUQnumber: maps[i]['id'] as int?,
          page: maps[i]['page'] as int?,
        );
      });

      stopwatch.stop();
      if (kDebugMode && stopwatch.elapsedMilliseconds > 50) {
        print(
          '[DatabaseService] ⚠️ Slow query: getVersesForSurah($surahId) took ${stopwatch.elapsedMilliseconds}ms',
        );
      }

      // Store in cache
      _versesSurahCache.put(surahId, result);

      return result;
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error querying surah $surahId: $e',
        error: e,
      );
      return [];
    }
  }

  /// Total pages in Madani Mushaf
  static const int totalQuranPages = 604;

  /// Get verses for a specific Mushaf page (with caching)
  /// Uses page column if available (faster), falls back to optimized Dart mapping
  Future<List<QuranVerse>> getVersesForPage(int pageNumber) async {
    if (pageNumber < 1 || pageNumber > totalQuranPages) {
      return [];
    }

    // Check cache first
    final cached = _versesPageCache.get(pageNumber);
    if (cached != null) {
      if (kDebugMode) {
        print('[DatabaseService] Cache HIT for page $pageNumber');
      }
      return cached;
    }

    final stopwatch = Stopwatch()..start();
    final db = await quranDatabase;
    try {
      List<QuranVerse> result;

      // Lazily check if page column exists (ensures fast path is used)
      if (_hasPageColumn == null) {
        await _checkPageColumn();
      }

      // Use page column if available (fastest)
      if (_hasPageColumn == true) {
        final List<Map<String, dynamic>> maps = await db.rawQuery(
          'SELECT id, * FROM `ALL` WHERE page = ? ORDER BY SURA_num, AYA_num ASC',
          [pageNumber],
        );

        if (maps.isNotEmpty) {
          result = maps
              .map(
                (map) => QuranVerse(
                  id: map['id'] as int?,
                  surahNumber: map['SURA_num'] as int,
                  surahName: map['SURA'] as String? ?? '',
                  ayaNumber: map['AYA_num'] as int,
                  text: _cleanVerseText(map['AYA'] as String),
                  page: pageNumber,
                ),
              )
              .toList();
        } else {
          // Page column exists but no results - use fallback
          result = await _getVersesForPageFallback(db, pageNumber);
        }
      } else {
        // No page column - use optimized fallback
        result = await _getVersesForPageFallback(db, pageNumber);
      }

      stopwatch.stop();
      if (kDebugMode && stopwatch.elapsedMilliseconds > 50) {
        print(
          '[DatabaseService] ⚠️ Slow query: getVersesForPage($pageNumber) took ${stopwatch.elapsedMilliseconds}ms',
        );
      }

      // Store in cache
      _versesPageCache.put(pageNumber, result);

      return result;
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error querying page $pageNumber: $e',
        error: e,
      );
      return [];
    }
  }

  /// Get a chunk of multiple ayahs that belong together.
  /// Chunks are defined in the 'chunks' column of the 'ALL' table.
  Future<ContentItem?> getChunk(int surah, int ayah) async {
    final stopwatch = Stopwatch()..start();
    final db = await quranDatabase;

    try {
      // 1. Resolve anchor row first.
      final anchorRows = await db.query(
        '`ALL`',
        columns: ['id', 'chunks'],
        where: 'SURA_num = ? AND AYA_num = ?',
        whereArgs: [surah, ayah],
        limit: 1,
      );

      if (anchorRows.isEmpty) return null;
      final anchorId = anchorRows.first['id'] as int;
      final chunkValue = anchorRows.first['chunks'] as int;

      // 2. Chunk ids can repeat in distant parts of the DB; use contiguous ID range.
      final prevDifferentId = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT MAX(id) FROM `ALL` WHERE id < ? AND chunks != ?',
          [anchorId, chunkValue],
        ),
      );
      final nextDifferentId = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT MIN(id) FROM `ALL` WHERE id > ? AND chunks != ?',
          [anchorId, chunkValue],
        ),
      );
      final maxId =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT MAX(id) FROM `ALL`'),
          ) ??
          anchorId;

      final startId = (prevDifferentId ?? 0) + 1;
      final endId = nextDifferentId != null ? nextDifferentId - 1 : maxId;

      // 3. Fetch all verses in this contiguous chunk range.
      final List<Map<String, dynamic>> chunkVerses = await db.query(
        '`ALL`',
        columns: ['id', 'SURA_num', 'AYA_num', 'AYA', 'page'],
        where: 'id BETWEEN ? AND ?',
        whereArgs: [startId, endId],
        orderBy: 'id ASC',
      );

      if (chunkVerses.isEmpty) return null;

      // 4. Process verses and build text
      final List<String> texts = [];
      int? firstAyah;
      int? lastAyah;
      int? firstSura;
      int? lastSura;
      int? startPage;

      for (var row in chunkVerses) {
        final rowSura = row['SURA_num'] as int;
        final rowAya = row['AYA_num'] as int;
        final rawText = row['AYA'] as String;

        if (firstAyah == null) {
          firstAyah = rowAya;
          firstSura = rowSura;
          startPage = row['page'] as int?;
        }
        lastAyah = rowAya;
        lastSura = rowSura;

        // Clean text and append ayah number decoration: (N)
        final cleanText = _cleanVerseText(rawText);
        // Use Arabic digits for verse ending
        final arabicAyahNum = _toArabicDigits(rowAya);
        texts.add('$cleanText \uFD3F$arabicAyahNum\uFD3E');
      }

      final surahInfo = await getSurahInfo(firstSura!);
      final surahName = surahInfo?.nameAr ?? 'Surah $firstSura';

      // 5. Build reference with Arabic numerals (e.g., "Al-Baqarah ٢:٤-٥")
      // final arabicFirstSura = _toArabicDigits(firstSura);
      final arabicFirstAyah = _toArabicDigits(firstAyah!);

      String reference = '$surahName $arabicFirstAyah';

      if (firstAyah != lastAyah || firstSura != lastSura) {
        final arabicLastAyah = _toArabicDigits(lastAyah!);
        if (firstSura == lastSura) {
          reference += '-$arabicLastAyah';
        } else {
          final endSurahInfo = await getSurahInfo(lastSura!);
          final endSurahName = endSurahInfo?.nameAr ?? 'Surah $lastSura';
          // final arabicLastSura = _toArabicDigits(lastSura); // Unused
          reference += ' - $endSurahName $arabicLastAyah';
        }
      }

      stopwatch.stop();
      if (kDebugMode && stopwatch.elapsedMilliseconds > 50) {
        print(
          '[DatabaseService] ⚠️ Slow query: getChunk($surah, $ayah) took ${stopwatch.elapsedMilliseconds}ms',
        );
      } else if (kDebugMode) {
        print(
          '[DatabaseService] Fetched chunk range [$startId..$endId] (chunk=$chunkValue) with ${chunkVerses.length} ayahs',
        );
      }

      return ContentItem(
        id: 'quran_${firstSura}_$firstAyah',
        type: 'quran',
        category: 'quran_reading',
        arabic: texts.join(' '),
        reference: reference,
        length: texts.join(' ').length > 200 ? 'long' : 'medium',
        tone: 'peaceful',
        ayahUQnumber: chunkVerses.first['id'] as int?,
        page: startPage,
        endAyahNum: lastAyah,
        endSurahNum: lastSura,
      );
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'DatabaseService: Error getting chunk for $surah:$ayah',
          error: e,
        );
      }
      return null;
    }
  }

  /// Get a specific Ayah by Surah and Ayah number
  Future<QuranVerse?> getAyah(int surah, int ayah) async {
    final db = await quranDatabase;
    try {
      final List<Map<String, dynamic>> maps = await db.rawQuery(
        'SELECT id, * FROM `ALL` WHERE SURA_num = ? AND AYA_num = ?',
        [surah, ayah],
      );

      if (maps.isNotEmpty) {
        final map = maps.first;
        // Ensure we get the page number
        int page = 1;
        if (map['page'] != null) {
          page = map['page'] as int;
        } else {
          // Fallback if page column missing in this specific row (unlikely if column exists)
          page = await getPageForAyah(surah, ayah);
        }

        return QuranVerse(
          id: map['id'] as int?,
          surahNumber: map['SURA_num'] as int,
          surahName: map['SURA'] as String? ?? '',
          ayaNumber: map['AYA_num'] as int,
          text: _cleanVerseText(map['AYA'] as String),
          page: page,
        );
      }
      return null;
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error getting ayah $surah:$ayah: $e',
        error: e,
      );
      return null;
    }
  }

  /// Get a specific Ayah by Page and Ayah number
  Future<QuranVerse?> getAyahByPage(int page, int ayah) async {
    final db = await quranDatabase;
    try {
      final List<Map<String, dynamic>> maps = await db.rawQuery(
        'SELECT id, * FROM `ALL` WHERE page = ? AND AYA_num = ?',
        [page, ayah],
      );

      if (maps.isNotEmpty) {
        final map = maps.first;
        return QuranVerse(
          id: map['id'] as int?,
          surahNumber: map['SURA_num'] as int,
          surahName: map['SURA'] as String? ?? '',
          ayaNumber: map['AYA_num'] as int,
          text: _cleanVerseText(map['AYA'] as String),
          page: page,
        );
      }
      return null;
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error getting ayah at page $page, ayah $ayah: $e',
        error: e,
      );
      return null;
    }
  }

  /// Get Tafseer (Muyasser) for a specific ayah
  Future<String?> getTafseer(int surahId, int ayahId) async {
    final db = await quranDatabase;
    try {
      // Query 'muyasser_text' from 'ALL' table
      final List<Map<String, dynamic>> maps = await db.query(
        '`ALL`',
        columns: ['muyasser_text'],
        where: 'SURA_num = ? AND AYA_num = ?',
        whereArgs: [surahId, ayahId],
        limit: 1,
      );

      if (maps.isNotEmpty) {
        return maps.first['muyasser_text'] as String?;
      }
      return null;
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error loading tafseer: $e',
        error: e,
      );
      return null;
    }
  }

  // Cache for simple quarter lookup
  List<Map<String, dynamic>>? _quartersCache;

  /// Get list of Hizb Quarters (Rub' al-Hizb) details
  /// Returns a list of maps containing {rub, surah, ayah} for each of the 240 quarters
  Future<List<Map<String, dynamic>>> getHizbQuarters() async {
    if (_quartersCache != null) return _quartersCache!;

    // Fallback to DB query logic
    final db = await quranDatabase;
    final quarters = <Map<String, dynamic>>[];

    // Quarter 1 always starts at Page 1, Surah 1, Ayah 1
    quarters.add({'rub': 1, 'page': 1, 'surah': 1, 'ayah': 1});

    try {
      final List<Map<String, dynamic>> maps = await db.query(
        '`ALL`',
        columns: ['page', 'SURA_num', 'AYA_num'],
        where: "AYA LIKE '%\\u06DE%'",
        orderBy: 'SURA_num, AYA_num ASC',
      );

      int rub = 2; // Start from 2nd text marker
      for (final map in maps) {
        if (map['page'] != null) {
          quarters.add({
            'rub': rub++,
            'page': map['page'] as int,
            'surah': map['SURA_num'] as int,
            'ayah': map['AYA_num'] as int,
          });
        }
      }
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error getting hizb quarters from DB: $e',
        error: e,
      );
    }

    _quartersCache = quarters;
    return quarters;
  }

  /// Get the Rub (Quarter) number for a specific ayah
  Future<int> getRubForAyah(int surah, int ayah) async {
    final quarters = await getHizbQuarters();

    // Find the last quarter that starts at or before this ayah
    int currentRub = 1;

    for (final q in quarters) {
      final qSurah = q['surah'] as int;
      final qAyah = q['ayah'] as int;
      final qRub = q['rub'] as int;

      if (surah > qSurah || (surah == qSurah && ayah >= qAyah)) {
        currentRub = qRub;
      } else {
        // We've passed the current position
        break;
      }
    }

    return currentRub;
  }

  /// Optimized fallback for getVersesForPage using single query with OR conditions
  Future<List<QuranVerse>> _getVersesForPageFallback(
    Database db,
    int pageNumber,
  ) async {
    final boundaries = getPageBoundariesForPage(pageNumber);
    if (boundaries == null || boundaries.isEmpty) return [];

    // Build single query with OR conditions instead of multiple queries
    final conditions = <String>[];
    final params = <dynamic>[];

    for (final boundary in boundaries) {
      final surah = boundary['surah'] as int;
      final startAya = boundary['startAya'] as int;
      final endAya = boundary['endAya'] as int;

      conditions.add('(SURA_num = ? AND AYA_num >= ? AND AYA_num <= ?)');
      params.addAll([surah, startAya, endAya]);
    }

    final sql =
        'SELECT id, * FROM `ALL` WHERE ${conditions.join(' OR ')} ORDER BY SURA_num, AYA_num ASC';

    final List<Map<String, dynamic>> maps = await db.rawQuery(sql, params);

    return maps
        .map(
          (map) => QuranVerse(
            id: map['id'] as int?,
            surahNumber: map['SURA_num'] as int,
            surahName: map['SURA'] as String? ?? '',
            ayaNumber: map['AYA_num'] as int,
            text: _cleanVerseText(map['AYA'] as String),
            page: pageNumber,
          ),
        )
        .toList();
  }

  /// Get all supplications
  Future<List<ContentItem>> getAllSupplications() async {
    final db = await hisnDatabase;
    try {
      final List<Map<String, dynamic>> maps = await db.rawQuery('''
        SELECT a.id, a.arabic_text, c.name_ar as category_name
        FROM adhkar a
        LEFT JOIN categories c ON a.category_id = c.id
      ''');

      return List.generate(maps.length, (i) {
        final text = maps[i]['arabic_text'] ?? '';

        return ContentItem(
          id: 'adhkar_${maps[i]['id'] ?? i}',
          type: 'supplication',
          category: maps[i]['category_name'] ?? 'أذكار',
          arabic: text.toString(),
          reference: 'حصن المسلم',
          source: 'Hisnul Muslim',
          length: 'medium',
          tone: 'reflective',
        );
      });
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error loading supplications: $e',
        error: e,
      );
      return [];
    }
  }

  /// Get all adhkar categories with counts
  Future<List<AdhkarCategory>> getAdhkarCategories() async {
    final db = await hisnDatabase;
    try {
      // Query categories table with count from adhkar table
      final List<Map<String, dynamic>> categories = await db.rawQuery('''
        SELECT 
          c.id,
          c.name_ar,
          c.name_en,
          c.display_order,
          COUNT(a.id) as count
        FROM categories c
        LEFT JOIN adhkar a ON c.id = a.category_id
        GROUP BY c.id
        ORDER BY c.display_order ASC
      ''');

      if (kDebugMode) {
        print('[DatabaseService] Found ${categories.length} adhkar categories');
      }

      return List.generate(categories.length, (i) {
        final row = categories[i];
        return AdhkarCategory(
          id: row['id'] as int? ?? i + 1,
          nameAr: row['name_ar'] as String? ?? 'أذكار',
          nameEn: row['name_en'] as String?,
          adhkarCount: row['count'] as int? ?? 0,
          sortOrder: row['display_order'] as int? ?? i,
        );
      });
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error loading adhkar categories: $e',
        error: e,
      );
      return [];
    }
  }

  /// Get adhkar for a specific category (with caching)
  Future<List<AdhkarItem>> getAdhkarByCategory(int categoryId) async {
    // Check cache first
    final cached = _adhkarCategoryCache.get(categoryId);
    if (cached != null) {
      if (kDebugMode) {
        print('[DatabaseService] Cache HIT for adhkar category $categoryId');
      }
      return cached;
    }

    final stopwatch = Stopwatch()..start();
    final db = await hisnDatabase;
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        'adhkar',
        where: 'category_id = ?',
        whereArgs: [categoryId],
        orderBy: 'id ASC',
      );

      final result = List.generate(maps.length, (i) {
        return AdhkarItem.fromDb(maps[i]);
      });

      stopwatch.stop();
      if (kDebugMode && stopwatch.elapsedMilliseconds > 50) {
        print(
          '[DatabaseService] ⚠️ Slow query: getAdhkarByCategory($categoryId) took ${stopwatch.elapsedMilliseconds}ms',
        );
      }

      // Store in cache
      _adhkarCategoryCache.put(categoryId, result);

      return result;
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error loading adhkar for category $categoryId: $e',
        error: e,
      );
      return [];
    }
  }

  /// Get adhkar by category name (searches categories table)
  Future<List<AdhkarItem>> getAdhkarByCategoryName(String categoryName) async {
    final category = await getCategoryByName(categoryName);
    if (category == null) return [];
    return getAdhkarByCategory(category.id);
  }

  /// Get category object by name
  Future<AdhkarCategory?> getCategoryByName(String name) async {
    final db = await hisnDatabase;
    try {
      final List<Map<String, dynamic>> categoryResult = await db.query(
        'categories',
        where: 'name_ar LIKE ? OR name_en LIKE ?',
        whereArgs: ['%$name%', '%$name%'],
        limit: 1,
      );

      if (categoryResult.isEmpty) return null;

      final row = categoryResult.first;
      return AdhkarCategory(
        id: row['id'] as int? ?? 0,
        nameAr: row['name_ar'] as String? ?? 'أذكار',
        nameEn: row['name_en'] as String?,
        adhkarCount: 0, // Count not strictly needed for navigation
        sortOrder: row['display_order'] as int? ?? 0,
      );
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error finding category "$name": $e',
        error: e,
      );
      return null;
    }
  }

  /// Get a single adhkar by ID
  Future<AdhkarItem?> getAdhkarById(int id) async {
    final db = await hisnDatabase;
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        'adhkar',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );

      if (maps.isNotEmpty) {
        return AdhkarItem.fromDb(maps.first);
      }
      return null;
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error loading adhkar $id: $e',
        error: e,
      );
      return null;
    }
  }

  /// Get the category for a specific adhkar item by its ID
  /// Used for precise navigation from overlay
  Future<AdhkarCategory?> getCategoryForAdhkar(int adhkarId) async {
    final db = await hisnDatabase;
    try {
      // Join adhkar with categories to get the category
      final List<Map<String, dynamic>> maps = await db.rawQuery(
        '''
        SELECT c.id, c.name_ar, c.name_en, c.display_order
        FROM adhkar a
        JOIN categories c ON a.category_id = c.id
        WHERE a.id = ?
        LIMIT 1
      ''',
        [adhkarId],
      );

      if (maps.isNotEmpty) {
        final row = maps.first;
        return AdhkarCategory(
          id: row['id'] as int? ?? 0,
          nameAr: row['name_ar'] as String? ?? 'أذكار',
          nameEn: row['name_en'] as String?,
          adhkarCount: 0,
          sortOrder: row['display_order'] as int? ?? 0,
        );
      }
      return null;
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error getting category for adhkar $adhkarId: $e',
        error: e,
      );
      return null;
    }
  }

  /// Search adhkar by text
  Future<List<AdhkarItem>> searchAdhkar(String query) async {
    final db = await hisnDatabase;
    try {
      final List<Map<String, dynamic>> maps = await db.rawQuery(
        '''
        SELECT a.* FROM adhkar a
        LEFT JOIN categories c ON a.category_id = c.id
        WHERE a.arabic_text LIKE ? OR a.translation_en LIKE ? OR c.name_ar LIKE ? OR c.name_en LIKE ?
        ORDER BY a.id ASC
      ''',
        ['%$query%', '%$query%', '%$query%', '%$query%'],
      );

      return List.generate(maps.length, (i) {
        return AdhkarItem.fromDb(maps[i]);
      });
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error searching adhkar: $e',
        error: e,
      );
      return [];
    }
  }

  /// Get favorite adhkar
  /// Joins adhkar table with user_favorites table
  Future<List<AdhkarItem>> getFavoriteAdhkar() async {
    final db = await hisnDatabase;
    try {
      // Check if table exists first prevents crashes if table missing
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='user_favorites'",
      );

      if (tables.isEmpty) {
        if (kDebugMode) {
          print('[DatabaseService] user_favorites table not found');
        }
        return [];
      }

      final List<Map<String, dynamic>> maps = await db.rawQuery('''
        SELECT a.* 
        FROM adhkar a
        JOIN user_favorites f ON a.id = f.adhkar_id
        ORDER BY f.added_date DESC
      ''');

      return List.generate(maps.length, (i) {
        return AdhkarItem.fromDb(maps[i]);
      });
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error loading favorites: $e',
        error: e,
      );
      return [];
    }
  }

  /// Get multiple surahs in a single query (for batched initialization)
  Future<List<ContentItem>> getVersesForMultipleSurahs(
    List<int> surahIds,
  ) async {
    if (surahIds.isEmpty) return [];

    final stopwatch = Stopwatch()..start();
    final db = await quranDatabase;
    try {
      // Build IN clause
      final placeholders = surahIds.map((_) => '?').join(', ');
      final sql =
          'SELECT id, * FROM `ALL` WHERE SURA_num IN ($placeholders) ORDER BY SURA_num, AYA_num ASC';

      final List<Map<String, dynamic>> maps = await db.rawQuery(sql, surahIds);

      final result = List.generate(maps.length, (i) {
        final surahId = maps[i]['SURA_num'] as int;
        return ContentItem(
          id: 'quran_${surahId}_${maps[i]['AYA_num']}',
          type: 'quran',
          category: 'general',
          arabic: _cleanVerseText(maps[i]['AYA'] as String),
          reference: 'Surah $surahId:${maps[i]['AYA_num']}',
          source: 'Noble Quran',
          length: 'medium',
          tone: 'peaceful',
          ayahUQnumber: maps[i]['id'] as int?,
          page: maps[i]['page'] as int?,
        );
      });

      stopwatch.stop();
      if (kDebugMode) {
        print(
          '[DatabaseService] getVersesForMultipleSurahs(${surahIds.length} surahs) took ${stopwatch.elapsedMilliseconds}ms',
        );
      }

      return result;
    } catch (e) {
      ErrorHandler.logError(
        '[DatabaseService] Error querying multiple surahs: $e',
        error: e,
      );
      return [];
    }
  }

  // ============== Cache Management Methods ==============

  /// Clear all caches
  void clearCache() {
    _versesPageCache.clear();
    _versesSurahCache.clear();
    _adhkarCategoryCache.clear();
    if (kDebugMode) {
      print('[DatabaseService] All caches cleared');
    }
  }

  /// Clear page cache only
  void clearPageCache() {
    _versesPageCache.clear();
    if (kDebugMode) {
      print('[DatabaseService] Page cache cleared');
    }
  }

  /// Clear surah cache only
  void clearSurahCache() {
    _versesSurahCache.clear();
    if (kDebugMode) {
      print('[DatabaseService] Surah cache cleared');
    }
  }

  /// Clear adhkar cache only
  void clearAdhkarCache() {
    _adhkarCategoryCache.clear();
    if (kDebugMode) {
      print('[DatabaseService] Adhkar cache cleared');
    }
  }

  /// Get cache statistics for monitoring
  Map<String, dynamic> getCacheStats() {
    return {
      'pageCache': {
        'size': _versesPageCache.length,
        'maxSize': 50,
        'hits': _versesPageCache.hits,
        'misses': _versesPageCache.misses,
        'hitRate': '${(_versesPageCache.hitRate * 100).toStringAsFixed(1)}%',
      },
      'surahCache': {
        'size': _versesSurahCache.length,
        'maxSize': 20,
        'hits': _versesSurahCache.hits,
        'misses': _versesSurahCache.misses,
        'hitRate': '${(_versesSurahCache.hitRate * 100).toStringAsFixed(1)}%',
      },
      'adhkarCache': {
        'size': _adhkarCategoryCache.length,
        'maxSize': 20,
        'hits': _adhkarCategoryCache.hits,
        'misses': _adhkarCategoryCache.misses,
        'hitRate':
            '${(_adhkarCategoryCache.hitRate * 100).toStringAsFixed(1)}%',
      },
    };
  }

  /// Print cache statistics (debug mode only)
  void printCacheStats() {
    if (!kDebugMode) return;

    final stats = getCacheStats();
    print('[DatabaseService] Cache Statistics:');
    print('  Page Cache: ${stats['pageCache']}');
    print('  Surah Cache: ${stats['surahCache']}');
    print('  Adhkar Cache: ${stats['adhkarCache']}');
  }

  // Helper to inspect schema for debugging
  Future<void> debugSchema() async {
    final db =
        await quranDatabase; // Changed from 'database' to 'quranDatabase'
    final tables = await db.rawQuery(
      'SELECT name FROM sqlite_master WHERE type="table"',
    );
    print('[DatabaseService] Tables: $tables');
    for (var table in tables) {
      final tableName = table['name'] as String;
      final columns = await db.rawQuery('PRAGMA table_info($tableName)');
      print('[DatabaseService] Columns for $tableName: $columns');
    }
  }

  /// Debug hisnul muslim schema
  Future<void> debugHisnSchema() async {
    final db = await hisnDatabase;
    final tables = await db.rawQuery(
      'SELECT name FROM sqlite_master WHERE type="table"',
    );
    print('[DatabaseService] Hisn Tables: $tables');
    for (var table in tables) {
      final tableName = table['name'] as String;
      final columns = await db.rawQuery('PRAGMA table_info($tableName)');
      print('[DatabaseService] Columns for $tableName: $columns');
    }
  }
}
