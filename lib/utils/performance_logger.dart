// lib/utils/performance_logger.dart
// Performance metrics logger for startup and database optimization

import 'package:flutter/foundation.dart';

/// PerformanceLogger tracks and logs initialization and database performance metrics.
/// Only active in debug mode to avoid production overhead.
class PerformanceLogger {
  /// Singleton instance
  static final PerformanceLogger _instance = PerformanceLogger._internal();
  factory PerformanceLogger() => _instance;
  PerformanceLogger._internal();

  /// Start timestamps for each phase
  final Map<String, DateTime> _startTimes = {};

  /// Completed metrics (name -> duration in milliseconds)
  final Map<String, int> _metrics = {};

  /// Database query metrics
  final Map<String, List<int>> _queryTimes = {};

  /// Cache hit/miss tracking
  int _cacheHits = 0;
  int _cacheMisses = 0;

  /// Slow query threshold in milliseconds
  static const int slowQueryThreshold = 50;

  /// Start timing a phase
  void startPhase(String phaseName) {
    if (!kDebugMode) return;
    _startTimes[phaseName] = DateTime.now();
    print('[PerfLogger] ▶️ Started: $phaseName');
  }

  /// End timing a phase and record the duration
  void endPhase(String phaseName) {
    if (!kDebugMode) return;
    final startTime = _startTimes[phaseName];
    if (startTime == null) {
      print('[PerfLogger] ⚠️ No start time found for: $phaseName');
      return;
    }

    final duration = DateTime.now().difference(startTime);
    _metrics[phaseName] = duration.inMilliseconds;
    _startTimes.remove(phaseName);
    print(
      '[PerfLogger] ✅ Completed: $phaseName (${duration.inMilliseconds}ms)',
    );
  }

  /// Log a metric directly with a known duration
  void logMetric(String name, Duration duration) {
    if (!kDebugMode) return;
    _metrics[name] = duration.inMilliseconds;
    print('[PerfLogger] 📊 $name: ${duration.inMilliseconds}ms');
  }

  // ============== Database Query Tracking ==============

  /// Log a database query execution time
  void logQueryTime(String queryName, int milliseconds) {
    if (!kDebugMode) return;

    // Store query time for statistics
    _queryTimes.putIfAbsent(queryName, () => []);
    _queryTimes[queryName]!.add(milliseconds);

    // Warn on slow queries
    if (milliseconds > slowQueryThreshold) {
      print(
        '[PerfLogger] ⚠️ Slow query: $queryName took ${milliseconds}ms (threshold: ${slowQueryThreshold}ms)',
      );
    }
  }

  /// Record a cache hit
  void recordCacheHit() {
    if (!kDebugMode) return;
    _cacheHits++;
  }

  /// Record a cache miss
  void recordCacheMiss() {
    if (!kDebugMode) return;
    _cacheMisses++;
  }

  /// Get cache hit rate as a percentage
  double get cacheHitRate {
    final total = _cacheHits + _cacheMisses;
    if (total == 0) return 0.0;
    return (_cacheHits / total) * 100;
  }

  /// Get query statistics for a specific query type
  Map<String, dynamic> getQueryStats(String queryName) {
    final times = _queryTimes[queryName];
    if (times == null || times.isEmpty) {
      return {'count': 0};
    }

    final sorted = List<int>.from(times)..sort();
    final count = sorted.length;
    final avg = sorted.reduce((a, b) => a + b) / count;
    final p50 = sorted[(count * 0.5).floor()];
    final p95 = sorted[(count * 0.95).floor()];
    final p99 = sorted[(count * 0.99).floor()];

    return {
      'count': count,
      'avg': avg.toStringAsFixed(1),
      'p50': p50,
      'p95': p95,
      'p99': p99,
      'min': sorted.first,
      'max': sorted.last,
    };
  }

  /// Get all recorded metrics
  Map<String, int> get metrics => Map.unmodifiable(_metrics);

  /// Print a summary of all metrics
  void printSummary() {
    if (!kDebugMode) return;

    print('');
    print('╔══════════════════════════════════════════════════════════════╗');
    print('║               INITIALIZATION PERFORMANCE SUMMARY             ║');
    print('╠══════════════════════════════════════════════════════════════╣');

    int totalTime = 0;
    for (final entry in _metrics.entries) {
      final name = entry.key.padRight(35);
      final time = '${entry.value}ms'.padLeft(8);
      print('║  $name  $time                ║');
      if (!entry.key.startsWith('_')) {
        totalTime += entry.value;
      }
    }

    print('╠══════════════════════════════════════════════════════════════╣');
    final totalStr = '${totalTime}ms'.padLeft(8);
    print(
      '║  TOTAL STARTUP TIME                         $totalStr                ║',
    );
    print('╚══════════════════════════════════════════════════════════════╝');
    print('');
  }

  /// Print database query statistics
  void printQueryStats() {
    if (!kDebugMode) return;

    print('');
    print('╔══════════════════════════════════════════════════════════════╗');
    print('║               DATABASE QUERY STATISTICS                      ║');
    print('╠══════════════════════════════════════════════════════════════╣');

    // Cache stats
    final total = _cacheHits + _cacheMisses;
    if (total > 0) {
      print(
        '${'║  Cache Hit Rate: ${cacheHitRate.toStringAsFixed(1)}% ($_cacheHits/$total)'.padRight(63)}║',
      );
      print('╠══════════════════════════════════════════════════════════════╣');
    }

    // Query stats
    for (final queryName in _queryTimes.keys) {
      final stats = getQueryStats(queryName);
      print('${'║  $queryName'.padRight(63)}║');
      print(
        '${'║    Count: ${stats['count']}, Avg: ${stats['avg']}ms, P50: ${stats['p50']}ms, P95: ${stats['p95']}ms'.padRight(63)}║',
      );
    }

    print('╚══════════════════════════════════════════════════════════════╝');
    print('');
  }

  /// Clear all metrics (useful for testing)
  void clear() {
    _startTimes.clear();
    _metrics.clear();
    _queryTimes.clear();
    _cacheHits = 0;
    _cacheMisses = 0;
  }
}
