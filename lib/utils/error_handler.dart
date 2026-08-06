// lib/utils/error_handler.dart
// Error handling and crash reporting utilities

import 'dart:async';
import 'dart:isolate';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException;

/// ErrorHandler provides centralized error handling and logging.
class ErrorHandler {
  static bool _handlersInstalled = false;
  static bool _collectionConfigured = false;
  static RawReceivePort? _isolateErrorPort;

  /// Initialize global error handling and Crashlytics hooks.
  static Future<void> initialize() async {
    _tryConfigureCrashlyticsCollection();

    if (_handlersInstalled) {
      return;
    }

    // Catch Flutter framework errors.
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      logError(
        'Flutter framework fatal error',
        error: details.exception,
        stackTrace: details.stack,
        fatal: true,
        flutterErrorDetails: details,
      );
    };

    // Catch uncaught async errors.
    PlatformDispatcher.instance.onError = (error, stack) {
      reportFatalError(
        'Uncaught async fatal error',
        error: error,
        stackTrace: stack,
      );
      return true;
    };

    _initializeIsolateErrorListener();

    _handlersInstalled = true;

    if (kDebugMode) {
      debugPrint('[ErrorHandler] Initialized');
    }
  }

  /// Log an error message and send it to Crashlytics when available.
  static void logError(
    String message, {
    dynamic error,
    StackTrace? stackTrace,
    bool fatal = false,
    FlutterErrorDetails? flutterErrorDetails,
  }) {
    // A missing platform channel means we are on a background isolate with no
    // plugin registrant (FCM handler, WorkManager callback). That is a normal
    // runtime condition, not a defect, and reporting it as an error produced
    // thousands of non-fatal Crashlytics events per release. Keep it visible as
    // a breadcrumb instead.
    if (!fatal && error is MissingPluginException) {
      logWarning('$message (platform channel unavailable on this isolate)');
      return;
    }

    final resolvedStackTrace = stackTrace ?? StackTrace.current;

    if (kDebugMode) {
      debugPrint('[ERROR] $message');
      if (error != null) debugPrint('Details: $error');
      debugPrint('Stack: $resolvedStackTrace');
    }

    _logToCrashlytics('[ERROR] $message');
    _recordErrorToCrashlytics(
      message: message,
      error: error,
      stackTrace: resolvedStackTrace,
      fatal: fatal,
      flutterErrorDetails: flutterErrorDetails,
    );
  }

  /// Report a fatal error to Crashlytics.
  static void reportFatalError(
    String message, {
    required dynamic error,
    StackTrace? stackTrace,
    FlutterErrorDetails? flutterErrorDetails,
  }) {
    logError(
      message,
      error: error,
      stackTrace: stackTrace,
      fatal: true,
      flutterErrorDetails: flutterErrorDetails,
    );
  }

  /// Set a custom key on the active Crashlytics session for crash context.
  ///
  /// Keys are overwritten on each call; the last value before a crash is what
  /// appears in the report. Use this for high-signal state snapshots such as
  /// current screen, last API operation, or background task entry.
  ///
  /// No-ops silently when Firebase is not yet initialized or in debug mode.
  static void setKey(String key, dynamic value) {
    if (Firebase.apps.isEmpty) {
      return;
    }

    _tryConfigureCrashlyticsCollection();

    unawaited(
      FirebaseCrashlytics.instance
          .setCustomKey(key, value.toString())
          .catchError((_) {}),
    );
  }

  /// Log a warning message.
  static void logWarning(String message) {
    if (kDebugMode) debugPrint('[WARN] $message');
    _logToCrashlytics('[WARN] $message');
  }

  /// Log an info message.
  static void logInfo(String message) {
    if (kDebugMode) debugPrint('[INFO] $message');
    _logToCrashlytics('[INFO] $message');
  }

  /// Log an event for analytics.
  static void logEvent(String event, {Map<String, dynamic>? parameters}) {
    final payload = parameters == null ? event : '$event $parameters';
    if (kDebugMode) debugPrint('[EVENT] $payload');
    _logToCrashlytics('[EVENT] $payload');
  }

  /// Log a performance metric.
  static void logPerformance(String operation, int durationMs) {
    final message = '$operation took ${durationMs}ms';
    if (kDebugMode) debugPrint('[PERF] $message');
    _logToCrashlytics('[PERF] $message');
  }

  /// Wrap an async operation with error handling.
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

  /// Wrap a sync operation with error handling.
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

  static void _tryConfigureCrashlyticsCollection() {
    if (_collectionConfigured || Firebase.apps.isEmpty) {
      return;
    }

    _collectionConfigured = true;

    unawaited(
      FirebaseCrashlytics.instance
          .setCrashlyticsCollectionEnabled(!kDebugMode)
          .catchError((_) {
            _collectionConfigured = false;
          }),
    );
  }

  static void _initializeIsolateErrorListener() {
    if (_isolateErrorPort != null) {
      return;
    }

    _isolateErrorPort = RawReceivePort((dynamic pair) {
      try {
        final values = pair as List<dynamic>;
        final isolateError = values.first;
        final isolateStack = values.length > 1 ? values[1]?.toString() : null;
        reportFatalError(
          'Uncaught isolate fatal error',
          error: isolateError,
          stackTrace: isolateStack == null
              ? StackTrace.current
              : StackTrace.fromString(isolateStack),
        );
      } catch (_) {
        // Avoid recursive crashes while handling isolate errors.
      }
    });

    Isolate.current.addErrorListener(_isolateErrorPort!.sendPort);
  }

  static void _logToCrashlytics(String message) {
    if (Firebase.apps.isEmpty) {
      return;
    }

    _tryConfigureCrashlyticsCollection();

    unawaited(FirebaseCrashlytics.instance.log(message).catchError((_) {}));
  }

  static void _recordErrorToCrashlytics({
    required String message,
    required dynamic error,
    required StackTrace stackTrace,
    required bool fatal,
    required FlutterErrorDetails? flutterErrorDetails,
  }) {
    if (Firebase.apps.isEmpty) {
      return;
    }

    _tryConfigureCrashlyticsCollection();

    if (flutterErrorDetails != null) {
      final future = fatal
          ? FirebaseCrashlytics.instance.recordFlutterFatalError(
              flutterErrorDetails,
            )
          : FirebaseCrashlytics.instance.recordFlutterError(
              flutterErrorDetails,
            );
      unawaited(future.catchError((_) {}));
      return;
    }

    final reportedError = error ?? Exception(message);
    unawaited(
      FirebaseCrashlytics.instance
          .recordError(reportedError, stackTrace, fatal: fatal, reason: message)
          .catchError((_) {}),
    );
  }
}

/// Performance timing utility.
class PerformanceTimer {
  final String _name;
  final Stopwatch _stopwatch;

  PerformanceTimer(this._name) : _stopwatch = Stopwatch()..start();

  /// Stop the timer and log the result.
  void stop() {
    _stopwatch.stop();
    ErrorHandler.logPerformance(_name, _stopwatch.elapsedMilliseconds);
  }

  /// Get elapsed time without stopping.
  int get elapsedMs => _stopwatch.elapsedMilliseconds;
}
