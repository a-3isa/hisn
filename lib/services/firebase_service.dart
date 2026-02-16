// lib/services/firebase_service.dart
// Firebase and FCM initialization service

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../firebase_options.dart';
import '../utils/error_handler.dart';

/// FirebaseService handles Firebase and FCM initialization in a non-blocking way.
class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  bool _isInitialized = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _lastConnectivityState = false;

  /// Initialize Firebase without blocking the main thread indefinitely.
  /// Calls Firebase.initializeApp and sets up FCM.
  Future<void> safeInitialize() async {
    if (_isInitialized) return;

    try {
      if (kDebugMode) {
        debugPrint('[FirebaseService] Ã°Å¸Å¡â‚¬ Starting Firebase initialization...');
      }

      // Initialize Firebase core
      // We still await this initially but we'll move the FCM part to a background task
      // to allow the app to boot faster. initializeApp is usually fast if the SDK
      // is already configured, but FCM calls are the ones that hang.
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      _isInitialized = true;

      if (kDebugMode) {
        debugPrint('[FirebaseService] Ã¢Å“â€¦ Firebase Core initialized');
      }

      // Start FCM setup in background without awaiting it to unblock app startup
      // ignore: unawaited_futures
      _setupFCMInBackground();
    } catch (e) {
      ErrorHandler.logError('Firebase initialization failed', error: e);
    }
  }

  static const String _healthCheckTopic = 'health_check';
  static const int _maxSubscriptionRetries = 3;
  static const Duration _subscriptionTimeout = Duration(seconds: 15);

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

    _connectivitySubscription =
        Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> result) {
      final hasConnectivity =
          result.isNotEmpty && result.any((r) => r != ConnectivityResult.none);
      if (hasConnectivity && !_lastConnectivityState) {
        if (kDebugMode) {
          debugPrint(
            '[FirebaseService] Ã°Å¸Å’Â Connectivity restored - retrying health_check topic subscription',
          );
        }
        ensureHealthCheckTopicSubscribed().catchError((_) {});
      }
      _lastConnectivityState = hasConnectivity;
    });
  }

  /// Sets up FCM listeners and subscriptions in the background.
  Future<void> _setupFCMInBackground() async {
    try {
      // Set up foreground message handler
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (kDebugMode) {
          debugPrint('Ã¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢Â');
          debugPrint('[FirebaseService] Ã°Å¸â€â€ FCM FOREGROUND MESSAGE RECEIVED');
          debugPrint('[FirebaseService]    MessageId: ${message.messageId}');
          debugPrint('[FirebaseService]    Data: ${message.data}');
          debugPrint('Ã¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢Â');
        }
      });

      // Re-subscribe on token refresh so topic binding survives token rotation.
      FirebaseMessaging.instance.onTokenRefresh.listen((_) {
        ensureHealthCheckTopicSubscribed().catchError((_) {});
      });

      // Subscribe to health_check topic - CRITICAL for FCM revive when service stops
      // Retry on timeout/failure so the app receives health pings from Cloud Function
      await _subscribeToHealthCheckTopicWithRetry();

      // Listen for connectivity restoration to retry subscription while app is in foreground
      _startConnectivityListener();

      if (kDebugMode) {
        final token = await FirebaseMessaging.instance.getToken().timeout(
          const Duration(seconds: 10),
          onTimeout: () => 'timeout',
        );
        debugPrint('[FirebaseService] FCM Token: $token');
        debugPrint('[FirebaseService] Ã¢Å“â€¦ FCM background setup complete');
      }
    } catch (e) {
      ErrorHandler.logError(
        'FCM setup failed - health_check topic may not be subscribed',
        error: e,
      );
    }
  }

  /// Subscribes to health_check topic with retries. Required for FCM revive feature.
  /// Skips gracefully if no internet - will retry when ensureHealthCheckTopicSubscribed
  /// is called (e.g. on app resume when user regains connection).
  Future<void> _subscribeToHealthCheckTopicWithRetry() async {
    if (!await _hasConnectivity()) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseService] Ã¢Å¡Â Ã¯Â¸Â No internet - skipping health_check topic subscription. '
          'Will retry when connection is available.',
        );
      }
      return;
    }

    for (var attempt = 1; attempt <= _maxSubscriptionRetries; attempt++) {
      try {
        await FirebaseMessaging.instance
            .subscribeToTopic(_healthCheckTopic)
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
            '[FirebaseService] Ã¢Å“â€¦ Subscribed to $_healthCheckTopic topic (attempt $attempt)',
          );
        }
        return;
      } catch (e) {
        if (attempt == _maxSubscriptionRetries) {
          ErrorHandler.logError(
            'FCM health_check topic subscription failed after $_maxSubscriptionRetries attempts',
            error: e,
          );
          rethrow;
        }
        if (kDebugMode) {
          debugPrint(
            '[FirebaseService] Ã¢Å¡Â Ã¯Â¸Â Topic subscribe attempt $attempt failed: $e. Retrying...',
          );
        }
        await Future<void>.delayed(Duration(seconds: attempt * 2));
      }
    }
  }

  /// Call this when app comes to foreground to ensure topic subscription is active.
  /// Use if initial subscription may have failed (e.g. network was unavailable).
  /// No-op if offline - will succeed on next call once connection is restored.
  Future<void> ensureHealthCheckTopicSubscribed() async {
    if (!_isInitialized) return;
    if (!await _hasConnectivity()) return; // Retry next time app resumes
    try {
      await _subscribeToHealthCheckTopicWithRetry();
    } catch (_) {
      // Already logged in retry method
    }
  }

  /// Handle background messages (must be top-level or static)
  @pragma('vm:entry-point')
  static Future<void> firebaseMessagingBackgroundHandler(
    RemoteMessage message,
  ) async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (kDebugMode) {
      debugPrint('Ã¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢Â');
      debugPrint('[Background] Ã°Å¸â€â€ FCM BACKGROUND MESSAGE');
      debugPrint('[Background]    MessageId: ${message.messageId}');
      debugPrint('[Background]    Data: ${message.data}');
      debugPrint('Ã¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢ÂÃ¢â€¢Â');
    }
  }
}

