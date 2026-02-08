// lib/services/prayer_service.dart
// Prayer service for calculating prayer times and managing prayer tracking

import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:adhan/adhan.dart';

import '../models/prayer_time_settings.dart';
import '../models/prayer_record.dart';
import 'storage_service.dart';

/// PrayerService manages prayer times calculation and prayer tracking.
///
/// This service uses the adhan package to calculate prayer times based on
/// user's location and preferences, and tracks prayer completion.
class PrayerService {
  // Singleton instance
  static final PrayerService _instance = PrayerService._internal();
  factory PrayerService() => _instance;
  PrayerService._internal();

  /// Platform channel for native communication
  static const MethodChannel _channel = MethodChannel('com.hesn.app/prayer');

  /// Get today's prayer times based on user settings
  Future<PrayerTimes?> getTodayPrayerTimes() async {
    try {
      final settings = StorageService.loadPrayerSettings();

      if (!settings.enabled) {
        if (kDebugMode) {
          print('[PrayerService] Prayer tracking not enabled');
        }
        return null;
      }

      final coordinates = Coordinates(settings.latitude, settings.longitude);
      final params = _getCalculationParameters(settings);
      final prayerTimes = PrayerTimes.today(coordinates, params);

      return prayerTimes;
    } catch (e) {
      if (kDebugMode) {
        print('[PrayerService] Error calculating prayer times: $e');
      }
      return null;
    }
  }

  /// Get prayer times for a specific date
  Future<PrayerTimes?> getPrayerTimesForDate(DateTime date) async {
    try {
      final settings = StorageService.loadPrayerSettings();

      if (!settings.enabled) {
        return null;
      }

      final coordinates = Coordinates(settings.latitude, settings.longitude);
      final params = _getCalculationParameters(settings);
      final dateComponents = DateComponents(date.year, date.month, date.day);
      final prayerTimes = PrayerTimes(coordinates, dateComponents, params);

      return prayerTimes;
    } catch (e) {
      if (kDebugMode) {
        print('[PrayerService] Error calculating prayer times for date: $e');
      }
      return null;
    }
  }

  /// Get calculation parameters based on user settings
  CalculationParameters _getCalculationParameters(PrayerTimeSettings settings) {
    CalculationParameters params;

    switch (settings.calculationMethod) {
      case 'north_america':
        params = CalculationMethod.north_america.getParameters();
        break;
      case 'muslim_world_league':
        params = CalculationMethod.muslim_world_league.getParameters();
        break;
      case 'karachi':
        params = CalculationMethod.karachi.getParameters();
        break;
      case 'dubai':
        params = CalculationMethod.dubai.getParameters();
        break;
      case 'kuwait':
        params = CalculationMethod.kuwait.getParameters();
        break;
      case 'egyptian':
      default:
        params = CalculationMethod.egyptian.getParameters();
        break;
    }

    // Set madhab
    params.madhab = settings.madhab == 'hanafi' ? Madhab.hanafi : Madhab.shafi;

    return params;
  }

  /// Get the next upcoming prayer
  Future<Map<String, dynamic>?> getNextPrayer() async {
    final prayerTimes = await getTodayPrayerTimes();
    if (prayerTimes == null) return null;

    final now = DateTime.now();

    // Check each prayer time
    if (now.isBefore(prayerTimes.fajr)) {
      return {
        'name': PrayerName.fajr,
        'time': prayerTimes.fajr,
        'remaining': prayerTimes.fajr.difference(now),
      };
    } else if (now.isBefore(prayerTimes.dhuhr)) {
      return {
        'name': PrayerName.dhuhr,
        'time': prayerTimes.dhuhr,
        'remaining': prayerTimes.dhuhr.difference(now),
      };
    } else if (now.isBefore(prayerTimes.asr)) {
      return {
        'name': PrayerName.asr,
        'time': prayerTimes.asr,
        'remaining': prayerTimes.asr.difference(now),
      };
    } else if (now.isBefore(prayerTimes.maghrib)) {
      return {
        'name': PrayerName.maghrib,
        'time': prayerTimes.maghrib,
        'remaining': prayerTimes.maghrib.difference(now),
      };
    } else if (now.isBefore(prayerTimes.isha)) {
      return {
        'name': PrayerName.isha,
        'time': prayerTimes.isha,
        'remaining': prayerTimes.isha.difference(now),
      };
    }

    // If all prayers passed, get tomorrow's Fajr
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final tomorrowPrayerTimes = await getPrayerTimesForDate(tomorrow);
    if (tomorrowPrayerTimes != null) {
      return {
        'name': PrayerName.fajr,
        'time': tomorrowPrayerTimes.fajr,
        'remaining': tomorrowPrayerTimes.fajr.difference(now),
      };
    }

    return null;
  }

  /// Mark a prayer as completed
  Future<void> markPrayerCompleted(
    PrayerName prayerName, {
    DateTime? prayerTime,
  }) async {
    try {
      final record = PrayerRecord.forToday(prayerName, prayerTime: prayerTime);
      final completedRecord = record.markCompleted();

      await StorageService.savePrayerRecord(completedRecord);

      if (kDebugMode) {
        print(
          '[PrayerService] Prayer marked as completed: ${prayerName.displayName}',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        print('[PrayerService] Error marking prayer as completed: $e');
      }
    }
  }

  /// Check if a specific prayer is completed today
  Future<bool> isPrayerCompletedToday(PrayerName prayerName) async {
    final today = DateTime.now();
    final dateOnly = DateTime(today.year, today.month, today.day);
    final dateStr = dateOnly.toIso8601String().split('T')[0];

    // 1. Check Native Prefs (First priority as Overlay updates it directly)
    if (await StorageService.isPrayerCompletedNative(
      dateStr,
      prayerName.name,
    )) {
      // Sync back to internal Hive storage if missing/incomplete
      // This ensures statistics remain accurate
      final key = '${dateStr}_${prayerName.name}';
      final record = StorageService.loadPrayerRecord(key);
      if (record == null || !record.completed) {
        if (kDebugMode) {
          print(
            '[PrayerService] Syncing native completion to local Hive: ${prayerName.name}',
          );
        }
        // Mark as completed in Hive (without re-triggering native write if possible,
        // but markPrayerCompleted does write to native. Redundant write is safe.)
        await markPrayerCompleted(prayerName);
      }
      return true;
    }

    // 2. Check internal Hive record
    final key = '${dateStr}_${prayerName.name}';
    final record = StorageService.loadPrayerRecord(key);
    return record?.completed ?? false;
  }

  /// Get today's prayer completion status (all 5 prayers)
  Future<Map<PrayerName, bool>> getTodayPrayerStatus() async {
    final status = <PrayerName, bool>{};

    for (final prayer in PrayerName.values) {
      status[prayer] = await isPrayerCompletedToday(prayer);
    }

    return status;
  }

  /// Get prayer statistics for a date range
  Future<Map<String, dynamic>> getPrayerStatistics({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final records = StorageService.loadPrayerRecords(
      startDate: startDate,
      endDate: endDate,
    );

    final totalPrayers = records.length;
    final completedPrayers = records.where((r) => r.completed == true).length;
    final completionRate = totalPrayers > 0
        ? (completedPrayers / totalPrayers * 100).round()
        : 0;

    // Count by prayer name
    final byPrayer = <PrayerName, int>{};
    for (final prayer in PrayerName.values) {
      byPrayer[prayer] = records
          .where((r) => r.prayerName == prayer && r.completed == true)
          .length;
    }

    return {
      'total': totalPrayers,
      'completed': completedPrayers,
      'completionRate': completionRate,
      'byPrayer': byPrayer,
    };
  }

  /// Write next applicable prayer times to SharedPreferences for native code
  Future<void> syncPrayerTimesToNative() async {
    try {
      final now = DateTime.now();
      final todayPrayerTimes = await getTodayPrayerTimes();

      if (todayPrayerTimes == null) return;

      // Logic: For each prayer, if it has passed, use tomorrow's time.
      // This ensures that when native reads it, we are scheduling for the FUTURE.
      // However, native now STRICTLY checks for future times.
      // So if we send a past time, native will skip it (correctly preventing double-trigger).
      // But we want to ensure the *next* occurrence is scheduled.

      final tomorrow = now.add(const Duration(days: 1));
      final tomorrowPrayerTimes = await getPrayerTimesForDate(tomorrow);

      int getNextTime(DateTime todayTime, DateTime? tomorrowTime) {
        if (todayTime.isAfter(now)) {
          return todayTime.millisecondsSinceEpoch;
        } else {
          // Today's time passed, use tomorrow's if available
          return tomorrowTime?.millisecondsSinceEpoch ?? 0;
        }
      }

      await StorageService.savePrayerTimesForNative({
        'fajr': getNextTime(todayPrayerTimes.fajr, tomorrowPrayerTimes?.fajr),
        'dhuhr': getNextTime(
          todayPrayerTimes.dhuhr,
          tomorrowPrayerTimes?.dhuhr,
        ),
        'asr': getNextTime(todayPrayerTimes.asr, tomorrowPrayerTimes?.asr),
        'maghrib': getNextTime(
          todayPrayerTimes.maghrib,
          tomorrowPrayerTimes?.maghrib,
        ),
        'isha': getNextTime(todayPrayerTimes.isha, tomorrowPrayerTimes?.isha),
      });

      if (kDebugMode) {
        print(
          '[PrayerService] Prayer times synced to native storage (Next Occurrences)',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        print('[PrayerService] Error syncing prayer times to native: $e');
      }
    }
  }

  /// Check if the native prayer scheduler service is already running
  Future<bool> isPrayerSchedulerRunning() async {
    try {
      final bool isRunning = await _channel.invokeMethod(
        'isPrayerServiceRunning',
      );
      return isRunning;
    } catch (e) {
      if (kDebugMode) {
        print('[PrayerService] Error checking service status: $e');
      }
      return false;
    }
  }

  /// Start the native prayer scheduler service
  Future<void> startPrayerScheduler() async {
    try {
      // Always start/restart to ensure new alarms are scheduled
      // if (await isPrayerSchedulerRunning()) {
      //   if (kDebugMode) {
      //     print(
      //       '[PrayerService] Native service already running, skipping re-init',
      //     );
      //   }
      //   return;
      // }

      await _channel.invokeMethod('startPrayerScheduler');
      if (kDebugMode) {
        print('[PrayerService] Started native prayer scheduler');
      }
    } catch (e) {
      if (kDebugMode) {
        print('[PrayerService] Error starting prayer scheduler: $e');
      }
    }
  }

  /// Trigger a test Adhan immediately (Debug/Test purpose)
  Future<void> testAdhan() async {
    try {
      await _channel.invokeMethod('testAdhan');
      if (kDebugMode) {
        print('[PrayerService] Triggered test Adhan');
      }
    } catch (e) {
      if (kDebugMode) {
        print('[PrayerService] Error triggering test Adhan: $e');
      }
    }
  }
}
