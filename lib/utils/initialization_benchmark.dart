// lib/utils/initialization_benchmark.dart
// Initialization benchmark tool for development and testing

import 'package:flutter/foundation.dart';

import '../services/storage_service.dart';
import '../services/content_initializer.dart';
import '../services/frequency_manager.dart';
import '../services/app_monitor_service.dart';
import '../services/content_scheduler.dart';
import 'performance_logger.dart';

/// InitializationBenchmark provides methods to measure and analyze
/// service initialization performance.
/// Only available in debug mode.
class InitializationBenchmark {
  /// Singleton instance
  static final InitializationBenchmark _instance =
      InitializationBenchmark._internal();
  factory InitializationBenchmark() => _instance;
  InitializationBenchmark._internal();

  final PerformanceLogger _logger = PerformanceLogger();

  /// Measure StorageService initialization
  Future<Duration> measureStorageInit() async {
    if (!kDebugMode) return Duration.zero;

    final start = DateTime.now();
    await StorageService.init();
    final duration = DateTime.now().difference(start);
    _logger.logMetric('StorageService.init()', duration);
    return duration;
  }

  /// Measure ContentInitializer loading
  Future<Duration> measureContentLoading() async {
    if (!kDebugMode) return Duration.zero;

    final start = DateTime.now();
    final initializer = ContentInitializer();
    await initializer.loadLocalContent();
    final duration = DateTime.now().difference(start);
    _logger.logMetric('ContentInitializer.loadLocalContent()', duration);
    return duration;
  }

  /// Measure FrequencyManager initialization
  Duration measureFrequencyManagerInit(int dailyLimit) {
    if (!kDebugMode) return Duration.zero;

    final start = DateTime.now();
    FrequencyManager().initialize(dailyLimit);
    final duration = DateTime.now().difference(start);
    _logger.logMetric('FrequencyManager.initialize()', duration);
    return duration;
  }

  /// Measure AppMonitorService initialization
  Future<Duration> measureAppMonitorInit() async {
    if (!kDebugMode) return Duration.zero;

    final start = DateTime.now();
    await AppMonitorService().initialize([]);
    final duration = DateTime.now().difference(start);
    _logger.logMetric('AppMonitorService.initialize()', duration);
    return duration;
  }

  /// Measure ContentScheduler scheduling
  Future<Duration> measureContentScheduling() async {
    if (!kDebugMode) return Duration.zero;

    final start = DateTime.now();
    await ContentScheduler().ensureContentScheduled();
    final duration = DateTime.now().difference(start);
    _logger.logMetric('ContentScheduler.ensureContentScheduled()', duration);
    return duration;
  }

  /// Run a full cold start benchmark
  /// Measures each service independently and reports total time
  Future<Map<String, int>> runColdStartBenchmark() async {
    if (!kDebugMode) {
      return {};
    }

    print('\n╔══════════════════════════════════════════════════════════════╗');
    print('║               COLD START BENCHMARK                           ║');
    print('╚══════════════════════════════════════════════════════════════╝\n');

    final results = <String, int>{};

    // Storage (required first)
    final storageTime = await measureStorageInit();
    results['Storage Init'] = storageTime.inMilliseconds;

    // Content loading
    final contentLoadTime = await measureContentLoading();
    results['Content Loading'] = contentLoadTime.inMilliseconds;

    // FrequencyManager
    final frequencyTime = measureFrequencyManagerInit(20);
    results['FrequencyManager Init'] = frequencyTime.inMilliseconds;

    // AppMonitorService
    final appMonitorTime = await measureAppMonitorInit();
    results['AppMonitorService Init'] = appMonitorTime.inMilliseconds;

    // ContentScheduler
    final schedulerTime = await measureContentScheduling();
    results['ContentScheduler'] = schedulerTime.inMilliseconds;

    // Calculate total
    final total = results.values.fold(0, (sum, value) => sum + value);
    results['TOTAL'] = total;

    _logger.printSummary();

    return results;
  }

  /// Run a warm start benchmark (services already initialized)
  /// Should be much faster due to early return guards
  Future<Map<String, int>> runWarmStartBenchmark() async {
    if (!kDebugMode) {
      return {};
    }

    print('\n╔══════════════════════════════════════════════════════════════╗');
    print('║               WARM START BENCHMARK                           ║');
    print('╚══════════════════════════════════════════════════════════════╝\n');

    _logger.clear();
    final results = <String, int>{};

    // All these should return immediately due to _isInitialized checks
    final storageTime = await measureStorageInit();
    results['Storage Init (warm)'] = storageTime.inMilliseconds;

    final frequencyTime = measureFrequencyManagerInit(20);
    results['FrequencyManager Init (warm)'] = frequencyTime.inMilliseconds;

    final appMonitorTime = await measureAppMonitorInit();
    results['AppMonitorService Init (warm)'] = appMonitorTime.inMilliseconds;

    final total = results.values.fold(0, (sum, value) => sum + value);
    results['TOTAL (warm)'] = total;

    _logger.printSummary();

    return results;
  }

  /// Export benchmark results to a JSON-compatible map
  Map<String, dynamic> exportResults(Map<String, int> results) {
    return {
      'timestamp': DateTime.now().toIso8601String(),
      'platform': 'android',
      'metrics': results,
      'summary': {
        'total_ms': results['TOTAL'] ?? 0,
        'recommendation': _getRecommendation(results['TOTAL'] ?? 0),
      },
    };
  }

  String _getRecommendation(int totalMs) {
    if (totalMs < 500) {
      return 'Excellent - startup is very fast';
    } else if (totalMs < 1000) {
      return 'Good - startup is acceptable';
    } else if (totalMs < 2000) {
      return 'Fair - consider optimizing slow phases';
    } else {
      return 'Poor - significant optimization needed';
    }
  }
}
