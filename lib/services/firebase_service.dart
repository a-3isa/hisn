// lib/services/firebase_service.dart
// Firebase and FCM initialization service

import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import '../firebase_options.dart';
import '../utils/error_handler.dart';

/// FirebaseService handles Firebase and FCM initialization in a non-blocking way.
class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  bool _isInitialized = false;
  final Completer<void> _initCompleter = Completer<void>();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _lastConnectivityState = false;

  /// Whether Firebase has been successfully initialized.
  bool get isInitialized => _isInitialized;

  /// Completes when Firebase.initializeApp() finishes successfully.
  /// If initialization has already completed, returns immediately.
  /// If initialization fails, this future will never complete — callers
  /// should use a timeout.
  Future<void> get initialized => _initCompleter.future;

  /// Initialize Firebase without blocking the main thread indefinitely.
  /// Calls Firebase.initializeApp and sets up FCM.
  Future<void> safeInitialize() async {
    if (_isInitialized) return;

    try {
      if (kDebugMode) {
        debugPrint('[FirebaseService] Starting Firebase initialization...');
      }

      // Initialize Firebase core
      // We still await this initially but we'll move the FCM part to a background task
      // to allow the app to boot faster. initializeApp is usually fast if the SDK
      // is already configured, but FCM calls are the ones that hang.
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      _isInitialized = true;
      if (!_initCompleter.isCompleted) _initCompleter.complete();

      if (kDebugMode) {
        debugPrint('[FirebaseService] Firebase Core initialized');
      }

      // Start FCM setup in background without awaiting it to unblock app startup
      // ignore: unawaited_futures
      _setupFCMInBackground();
    } catch (e) {
      ErrorHandler.logError('Firebase initialization failed', error: e);
    }
  }

  static const String _healthCheckTopic = 'health_check';
  static const String _announcementsTopic = 'announcements';
  static const int _maxSubscriptionRetries = 3;
  static const Duration _subscriptionTimeout = Duration(seconds: 15);
  static const String _reviveSignalEndpoint = String.fromEnvironment(
    'REVIVE_SIGNAL_ENDPOINT',
    defaultValue:
        'https://us-central1-hisn-5b20c.cloudfunctions.net/reviveApi/v1/revive/signals',
  );
  static const String _reviveSignalBearer = String.fromEnvironment(
    'REVIVE_SIGNAL_BEARER',
    defaultValue: '',
  );
  static const String _reviveSignalSecret = String.fromEnvironment(
    'REVIVE_SIGNAL_SECRET',
    defaultValue: '',
  );

  int _subscriptionConsecutiveFailures = 0;
  DateTime? _subscriptionFirstFailureAt;
  DateTime? _lastReviveSignalAt;

  /// Returns true if device has internet (wifi or mobile data).
  Future<bool> _hasConnectivity() async {
    try {
      final result = await Connectivity().checkConnectivity();
      return result.isNotEmpty &&
          result.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  /// Listen for connectivity changes. When going from offline to online, retry
  /// FCM topic subscription so we subscribe even if user gains internet while in app.
  void _startConnectivityListener() {
    _connectivitySubscription?.cancel();
    _lastConnectivityState = false;
    Connectivity().checkConnectivity().then((r) {
      _lastConnectivityState =
          r.isNotEmpty && r.any((x) => x != ConnectivityResult.none);
    });

    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      List<ConnectivityResult> result,
    ) {
      final hasConnectivity =
          result.isNotEmpty && result.any((r) => r != ConnectivityResult.none);
      if (hasConnectivity && !_lastConnectivityState) {
        if (kDebugMode) {
          debugPrint(
            '[FirebaseService] Connectivity restored - retrying topic subscriptions',
          );
        }
        ensureTopicSubscriptions().catchError((_) {});
      }
      _lastConnectivityState = hasConnectivity;
    });
  }

  /// Sets up FCM listeners and subscriptions in the background.
  Future<void> _setupFCMInBackground() async {
    try {
      // Set up foreground message handler
      // T012: Log announcement type and deepLink for foreground messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (kDebugMode) {
          debugPrint('----------------------------------------');
          debugPrint('[FirebaseService] FCM FOREGROUND MESSAGE RECEIVED');
          debugPrint('[FirebaseService]    MessageId: ${message.messageId}');
          debugPrint('[FirebaseService]    Data: ${message.data}');
          final data = message.data;
          if (data.containsKey('type')) {
            debugPrint('[FirebaseService]    Announcement type: ${data['type']}');
            debugPrint('[FirebaseService]    Deep link: ${data['deepLink'] ?? 'none'}');
          }
          debugPrint('----------------------------------------');
        }
      });

      // Re-subscribe on token refresh so topic binding survives token rotation.
      FirebaseMessaging.instance.onTokenRefresh.listen((_) {
        ensureTopicSubscriptions().catchError((_) {});
      });

      // Subscribe to health_check + announcements topics
      // CRITICAL for FCM revive when service stops
      // Retry on timeout/failure so the app receives health pings from Cloud Function
      await _subscribeToTopicWithRetry(_healthCheckTopic);
      await _subscribeToTopicWithRetry(_announcementsTopic);

      // Listen for connectivity restoration to retry subscription while app is in foreground
      _startConnectivityListener();

      if (kDebugMode) {
        final token = await FirebaseMessaging.instance.getToken().timeout(
          const Duration(seconds: 10),
          onTimeout: () => 'timeout',
        );
        debugPrint('[FirebaseService] FCM Token: $token');
        debugPrint('[FirebaseService] FCM background setup complete');
      }
    } catch (e) {
      ErrorHandler.logError(
        'FCM setup failed - health_check topic may not be subscribed',
        error: e,
      );
    }
  }

  /// Subscribes to a single FCM topic with retries.
  /// Skips gracefully if no internet - will retry when ensureTopicSubscriptions
  /// is called (e.g. on app resume when user regains connection).
  Future<void> _subscribeToTopicWithRetry(String topic) async {
    if (!await _hasConnectivity()) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseService] No internet - skipping $topic topic subscription. '
          'Will retry when connection is available.',
        );
      }
      return;
    }

    for (var attempt = 1; attempt <= _maxSubscriptionRetries; attempt++) {
      try {
        await FirebaseMessaging.instance
            .subscribeToTopic(topic)
            .timeout(
              _subscriptionTimeout,
              onTimeout: () {
                throw TimeoutException(
                  'subscribeToTopic timed out after ${_subscriptionTimeout.inSeconds}s',
                );
              },
            );
        if (kDebugMode) {
          debugPrint(
            '[FirebaseService] Subscribed to $topic topic (attempt $attempt)',
          );
        }
        _subscriptionConsecutiveFailures = 0;
        _subscriptionFirstFailureAt = null;
        return;
      } catch (e) {
        if (attempt == _maxSubscriptionRetries) {
          await _recordSubscriptionFailureAndMaybeForward(
            source: 'flutter_firebase_service',
          );
          ErrorHandler.logError(
            'FCM $topic topic subscription failed after $_maxSubscriptionRetries attempts',
            error: e,
          );
          rethrow;
        }
        if (kDebugMode) {
          debugPrint(
            '[FirebaseService] Topic $topic subscribe attempt $attempt failed: $e. Retrying...',
          );
        }
        await Future<void>.delayed(Duration(seconds: attempt * 2));
      }
    }
  }

  /// Call this when app comes to foreground to ensure topic subscriptions are active.
  /// Use if initial subscription may have failed (e.g. network was unavailable).
  /// No-op if offline - will succeed on next call once connection is restored.
  Future<void> ensureTopicSubscriptions() async {
    if (!_isInitialized) return;
    if (!await _hasConnectivity()) return; // Retry next time app resumes
    try {
      await _subscribeToTopicWithRetry(_healthCheckTopic);
      await _subscribeToTopicWithRetry(_announcementsTopic);
    } catch (_) {
      // Already logged in retry method
    }
  }

  /// Legacy alias — existing callers (main.dart lifecycle) use this name.
  Future<void> ensureHealthCheckTopicSubscribed() => ensureTopicSubscriptions();

  /// Handle background messages (must be top-level or static)
  @pragma('vm:entry-point')
  static Future<void> firebaseMessagingBackgroundHandler(
    RemoteMessage message,
  ) async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (kDebugMode) {
      debugPrint('----------------------------------------');
      debugPrint('[Background] FCM BACKGROUND MESSAGE');
      debugPrint('[Background]    MessageId: ${message.messageId}');
      debugPrint('[Background]    Data: ${message.data}');
      debugPrint('----------------------------------------');
    }
  }

  Future<void> _recordSubscriptionFailureAndMaybeForward({
    required String source,
  }) async {
    final now = DateTime.now().toUtc();
    _subscriptionConsecutiveFailures += 1;
    _subscriptionFirstFailureAt ??= now;

    final windowSeconds = now
        .difference(_subscriptionFirstFailureAt!)
        .inSeconds;
    if (_subscriptionConsecutiveFailures < 3) return;
    if (windowSeconds > 5 * 60) {
      _subscriptionConsecutiveFailures = 1;
      _subscriptionFirstFailureAt = now;
      return;
    }

    if (_lastReviveSignalAt != null &&
        now.difference(_lastReviveSignalAt!).inMinutes < 5) {
      return;
    }

    _lastReviveSignalAt = now;
    await _forwardReviveAppFailureSignal(
      source: source,
      consecutiveFailures: _subscriptionConsecutiveFailures,
      failureWindowSeconds: windowSeconds <= 0 ? 1 : windowSeconds,
    );
  }

  Future<void> _forwardReviveAppFailureSignal({
    required String source,
    required int consecutiveFailures,
    required int failureWindowSeconds,
  }) async {
    if (_reviveSignalEndpoint.trim().isEmpty) return;
    final uri = Uri.tryParse(_reviveSignalEndpoint);
    if (uri == null) return;

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_reviveSignalBearer.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${_reviveSignalBearer.trim()}';
    }
    if (_reviveSignalSecret.trim().isNotEmpty) {
      headers['x-revive-signal-secret'] = _reviveSignalSecret.trim();
    }

    final payload = <String, dynamic>{
      'signalType': 'app_failure_threshold',
      'observedAt': nowIso(),
      'source': source,
      'sustainedWindowSeconds': 30,
      'consecutiveFailures': consecutiveFailures,
      'failureWindowSeconds': failureWindowSeconds,
      'metadata': <String, dynamic>{
        'platform': defaultTargetPlatform.name,
        'component': 'firebase_service',
      },
    };

    try {
      final response = await http
          .post(uri, headers: headers, body: jsonEncode(payload))
          .timeout(const Duration(seconds: 5));
      if (kDebugMode) {
        debugPrint(
          '[FirebaseService] revive signal forward response: ${response.statusCode}',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        'Failed forwarding app_failure_threshold signal to revive endpoint',
        error: e,
      );
    }
  }

  String nowIso() => DateTime.now().toUtc().toIso8601String();
}
