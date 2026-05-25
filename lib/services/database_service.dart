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
import 'storage_service.dart' show StorageService;
import '../models/adhkar_category.dart';
import '../models/content_item.dart';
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

/// DatabaseService manages SQLite database operations for Adhkar content.
///
/// **Purpose:**
/// Provides efficient access to Hisnul Muslim adhkar content
/// with caching and performance optimizations.
///
/// **Architecture:**
/// - Singleton pattern ensures single database connection
/// - Lazy initialization: Database loaded on first access
/// - LRU cache for frequently accessed queries
///
/// **Database:**
/// - Hisn database: Contains adhkar categories and items
///
/// **Performance Optimizations:**
/// - LRU cache for categories (20)
/// - Lazy loading: Only load what's needed
/// - Cache trimming on memory pressure
/// - Non-essential cache clearing on app pause
///
/// **Memory Management:**
/// - `clearNonEssentialCaches()`: Clears category cache
/// - `trimCaches()`: Reduces cache size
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

  // Future futures for database initialization (prevents race conditions)
  Future<Database>? _hisnDbFuture;

  // Re-entrancy guard: prevents overlapping initialize() calls from creating
  // parallel SharedPreferences / asset-copy work.
  Completer<void>? _initCompleter;
  bool _initialized = false;

  // LRU Cache for query results
  // Cache size: 20 categories
  final LruCache<int, List<AdhkarItem>> _adhkarCategoryCache = LruCache(20);

  /// Clear non-essential caches (for memory pressure)
  void clearNonEssentialCaches() {
    _adhkarCategoryCache.clear();
  }

  /// Trim caches to reduce memory usage
  void trimCaches() {
    _adhkarCategoryCache.trimToSize(10);
  }

  /// Get Hisn database (lazy loaded, singleton future)
  Future<Database> get hisnDatabase {
    _hisnDbFuture ??= _initDatabase('hisnul_muslim.sqlite');
    return _hisnDbFuture!;
  }

  /// Ensure only the Hisn database is ready.
  Future<void> ensureHisnReady() => hisnDatabase;

  /// Reset only the Hisn database future so ensureHisnReady() retries from scratch.
  void resetHisnDatabase() {
    _hisnDbFuture = null;
  }

  /// Ensure database is initialized and copied from assets if needed.
  ///
  /// Protected by a Completer guard so concurrent callers wait on the same
  /// Future instead of racing.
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

      await hisnDatabase;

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
    _hisnDbFuture = null;
    _initialized = false;
    _initCompleter = null;
    // Clearing caches is also a good idea on retry
    clearCache();
  }

  /// Get SharedPreferences without triggering a new getInstance() call.
  ///
  /// CRITICAL FIX: Previously, _initDatabase called
  /// SharedPreferences.getInstance() directly during startup.
  /// Since DatabaseService.initialize() runs in parallel with
  /// StorageService.init(), repeated preference reads could fight for the
  /// native file lock and freeze the splash flow.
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
      if (fileName == 'hisnul_muslim.sqlite') {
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

      if (fileName == 'hisnul_muslim.sqlite') {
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

  // ============== Cache Management Methods ==============

  /// Clear all caches
  void clearCache() {
    _adhkarCategoryCache.clear();
    if (kDebugMode) {
      print('[DatabaseService] All caches cleared');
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
    print('  Adhkar Cache: ${stats['adhkarCache']}');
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
