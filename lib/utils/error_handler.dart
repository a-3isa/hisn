// lib/utils/error_handler.dart
// Error handling and crash reporting utilities

import 'package:flutter/foundation.dart';

/// ErrorHandler provides centralized error handling and logging.
class ErrorHandler {
  /// Initialize error handling
  static Future<void> initialize() async {
    // Catch Flutter framework errors
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      logError(
        'Flutter error',
        error: details.exception,
        stackTrace: details.stack,
      );
    };

    // Catch async errors
    PlatformDispatcher.instance.onError = (error, stack) {
      logError('Platform error', error: error, stackTrace: stack);
      return true;
    };

    print('[ErrorHandler] Initialized');
  }

  /// Log an error message
  static void logError(
    String message, {
    dynamic error,
    StackTrace? stackTrace,
  }) {
    if (kDebugMode) {
      print('❌ ERROR: $message');
      if (error != null) print('Details: $error');
      if (stackTrace != null) print('Stack: $stackTrace');
    }

    // In production, send to crash reporting service
    // FirebaseCrashlytics.instance.log(message);
    // if (error != null) {
    //   FirebaseCrashlytics.instance.recordError(error, stackTrace);
    // }
  }

  /// Log a warning message
  static void logWarning(String message) {
    if (kDebugMode) {
      print('⚠️ WARNING: $message');
    }
  }

  /// Log an info message
  static void logInfo(String message) {
    if (kDebugMode) {
      print('ℹ️ INFO: $message');
    }
  }

  /// Log an event for analytics
  static void logEvent(String event, {Map<String, dynamic>? parameters}) {
    if (kDebugMode) {
      print('📊 EVENT: $event ${parameters ?? ""}');
    }
    // Log to Firebase Analytics if needed
    // FirebaseAnalytics.instance.logEvent(name: event, parameters: parameters);
  }

  /// Log a performance metric
  static void logPerformance(String operation, int durationMs) {
    if (kDebugMode) {
      print('⚡ PERF: $operation took ${durationMs}ms');
    }
  }

  /// Wrap an async operation with error handling
  static Future<T?> tryAsync<T>(
    Future<T> Function() operation, {
    required String operationName,
    T? fallback,
  }) async {
    try {
      return await operation();
    } catch (e, stackTrace) {
      logError(operationName, error: e, stackTrace: stackTrace);
      return fallback;
    }
  }

  /// Wrap a sync operation with error handling
  static T? trySync<T>(
    T Function() operation, {
    required String operationName,
    T? fallback,
  }) {
    try {
      return operation();
    } catch (e, stackTrace) {
      logError(operationName, error: e, stackTrace: stackTrace);
      return fallback;
    }
  }
}

/// Performance timing utility
class PerformanceTimer {
  final String _name;
  final Stopwatch _stopwatch;

  PerformanceTimer(this._name) : _stopwatch = Stopwatch()..start();

  /// Stop the timer and log the result
  void stop() {
    _stopwatch.stop();
    ErrorHandler.logPerformance(_name, _stopwatch.elapsedMilliseconds);
  }

  /// Get elapsed time without stopping
  int get elapsedMs => _stopwatch.elapsedMilliseconds;
}
