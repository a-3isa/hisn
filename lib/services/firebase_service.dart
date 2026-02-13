// lib/services/firebase_service.dart
// Firebase and FCM initialization service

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

  /// Initialize Firebase without blocking the main thread indefinitely.
  /// Calls Firebase.initializeApp and sets up FCM.
  Future<void> safeInitialize() async {
    if (_isInitialized) return;

    try {
      if (kDebugMode) {
        debugPrint('[FirebaseService] 🚀 Starting Firebase initialization...');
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
        debugPrint('[FirebaseService] ✅ Firebase Core initialized');
      }

      // Start FCM setup in background without awaiting it to unblock app startup
      _setupFCMInBackground();
    } catch (e) {
      ErrorHandler.logError('Firebase initialization failed', error: e);
    }
  }

  /// Sets up FCM listeners and subscriptions in the background.
  Future<void> _setupFCMInBackground() async {
    try {
      // Set up foreground message handler
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (kDebugMode) {
          debugPrint('════════════════════════════════════════');
          debugPrint('[FirebaseService] 🔔 FCM FOREGROUND MESSAGE RECEIVED');
          debugPrint('[FirebaseService]    MessageId: ${message.messageId}');
          debugPrint('[FirebaseService]    Data: ${message.data}');
          debugPrint('════════════════════════════════════════');
        }
      });

      // Handle background messages
      // This is usually set in main() but we can manage it here if needed.
      // Note: onBackgroundMessage must be called early.

      // Subscribe to health_check topic
      // We use a timeout to prevent hanging indefinitely
      await FirebaseMessaging.instance
          .subscribeToTopic("health_check")
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              if (kDebugMode) {
                debugPrint(
                  '[FirebaseService] ⚠️ FCM topic subscription timed out',
                );
              }
            },
          );

      if (kDebugMode) {
        final token = await FirebaseMessaging.instance.getToken().timeout(
          const Duration(seconds: 10),
          onTimeout: () => 'timeout',
        );
        debugPrint('[FirebaseService] FCM Token: $token');
        debugPrint('[FirebaseService] ✅ FCM background setup complete');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FirebaseService] ❌ FCM setup failed: $e');
      }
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
      debugPrint('════════════════════════════════════════');
      debugPrint('[Background] 🔔 FCM BACKGROUND MESSAGE');
      debugPrint('[Background]    MessageId: ${message.messageId}');
      debugPrint('[Background]    Data: ${message.data}');
      debugPrint('════════════════════════════════════════');
    }
  }
}
