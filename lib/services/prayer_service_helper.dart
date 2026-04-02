// lib/services/prayer_service_helper.dart
// Helper methods to integrate prayer service with native code and UI

import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../models/prayer_time_settings.dart';
import '../models/prayer_record.dart';
import 'prayer_service.dart';
import 'storage_service.dart';
import '../utils/error_handler.dart';

/// Helper class for prayer service integration with native code
class PrayerServiceHelper {
  static const MethodChannel _channel = MethodChannel('com.ahmed.app/prayer');

  /// Initialize prayer tracking
  static Future<void> initialize() async {
    try {
      final settings = StorageService.loadPrayerSettings();

      if (!settings.enabled) {
        if (kDebugMode) {
          print('[PrayerServiceHelper] Prayer tracking not enabled');
        }
        return;
      }

      // Calculate today's prayer times
      final prayerService = PrayerService();
      await prayerService.syncPrayerTimesToNative();

      // Start the native prayer scheduler service
      await startPrayerScheduler();

      if (kDebugMode) {
        print('[PrayerServiceHelper] Prayer tracking initialized');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[PrayerServiceHelper] Error initializing prayer tracking: $e',
        error: e,
      );
    }
  }

  /// Start the native prayer scheduler service
  static Future<void> startPrayerScheduler() async {
    try {
      await _channel.invokeMethod('startPrayerScheduler');
      if (kDebugMode) {
        print('[PrayerServiceHelper] Prayer scheduler started');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[PrayerServiceHelper] Error starting prayer scheduler: $e',
        error: e,
      );
    }
  }

  /// Stop the native prayer scheduler service
  static Future<void> stopPrayerScheduler() async {
    try {
      await _channel.invokeMethod('stopPrayerScheduler');
      if (kDebugMode) {
        print('[PrayerServiceHelper] Prayer scheduler stopped');
      }
    } catch (e) {
      ErrorHandler.logError(
        '[PrayerServiceHelper] Error stopping prayer scheduler: $e',
        error: e,
      );
    }
  }

  /// Update prayer settings and restart scheduler
  static Future<void> updatePrayerSettings(PrayerTimeSettings settings) async {
    try {
      // Save settings
      await StorageService.savePrayerSettings(settings);

      if (settings.enabled) {
        // Recalculate prayer times and sync to native
        final prayerService = PrayerService();
        await prayerService.syncPrayerTimesToNative();

        // Restart scheduler with new times
        await stopPrayerScheduler();
        await startPrayerScheduler();

        try {
          await _channel.invokeMethod('refreshPrayerWidget');
        } catch (_) {}

        if (kDebugMode) {
          print(
            '[PrayerServiceHelper] Prayer settings updated and scheduler restarted',
          );
        }
      } else {
        // Stop scheduler if disabled
        await stopPrayerScheduler();
        try {
          await _channel.invokeMethod('refreshPrayerWidget');
        } catch (_) {}
        if (kDebugMode) {
          print('[PrayerServiceHelper] Prayer tracking disabled');
        }
      }
    } catch (e) {
      ErrorHandler.logError(
        '[PrayerServiceHelper] Error updating prayer settings: $e',
        error: e,
      );
    }
  }

  /// Mark a prayer as completed (called from Flutter UI or native callback)
  static Future<void> markPrayerCompleted(PrayerName prayerName) async {
    try {
      final prayerService = PrayerService();
      await prayerService.markPrayerCompleted(prayerName);

      // Also update native storage
      await StorageService.markPrayerCompletedForNative(prayerName.name);

      if (kDebugMode) {
        print(
          '[PrayerServiceHelper] Prayer marked as completed: ${prayerName.displayName}',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[PrayerServiceHelper] Error marking prayer completed: $e',
        error: e,
      );
    }
  }

  /// Get today's prayer completion status (for UI display)
  static Future<Map<PrayerName, bool>> getTodayPrayerStatus() async {
    final prayerService = PrayerService();
    return await prayerService.getTodayPrayerStatus();
  }

  /// Request location permission
  static Future<bool> requestLocationPermission() async {
    try {
      final bool? granted = await _channel.invokeMethod(
        'requestLocationPermission',
      );
      return granted ?? false;
    } catch (e) {
      ErrorHandler.logError(
        '[PrayerServiceHelper] Error requesting location permission: $e',
        error: e,
      );
      return false;
    }
  }

  /// Get current location (latitude, longitude)
  static Future<Map<String, double>?> getCurrentLocation() async {
    try {
      final Map<dynamic, dynamic>? location = await _channel.invokeMethod(
        'getCurrentLocation',
      );

      if (location != null) {
        return {
          'latitude': location['latitude'] as double,
          'longitude': location['longitude'] as double,
        };
      }
      return null;
    } catch (e) {
      ErrorHandler.logError(
        '[PrayerServiceHelper] Error getting current location: $e',
        error: e,
      );
      return null;
    }
  }
}
