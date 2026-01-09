// lib/services/prayer_service.dart
// Prayer service for calculating prayer times and managing prayer tracking

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:adhan/adhan.dart';
import 'package:intl/intl.dart';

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

      if (kDebugMode) {
        print('[PrayerService] Today\'s prayer times calculated:');
        print('  Fajr: ${DateFormat.jm().format(prayerTimes.fajr)}');
        print('  Dhuhr: ${DateFormat.jm().format(prayerTimes.dhuhr)}');
        print('  Asr: ${DateFormat.jm().format(prayerTimes.asr)}');
        print('  Maghrib: ${DateFormat.jm().format(prayerTimes.maghrib)}');
        print('  Isha: ${DateFormat.jm().format(prayerTimes.isha)}');
      }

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
    final key =
        '${dateOnly.toIso8601String().split('T')[0]}_${prayerName.name}';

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

  /// Write today's prayer times to SharedPreferences for native code
  Future<void> syncPrayerTimesToNative() async {
    try {
      final prayerTimes = await getTodayPrayerTimes();
      if (prayerTimes == null) return;

      await StorageService.savePrayerTimesForNative({
        'fajr': prayerTimes.fajr.millisecondsSinceEpoch,
        'dhuhr': prayerTimes.dhuhr.millisecondsSinceEpoch,
        'asr': prayerTimes.asr.millisecondsSinceEpoch,
        'maghrib': prayerTimes.maghrib.millisecondsSinceEpoch,
        'isha': prayerTimes.isha.millisecondsSinceEpoch,
      });

      if (kDebugMode) {
        print('[PrayerService] Prayer times synced to native storage');
      }
    } catch (e) {
      if (kDebugMode) {
        print('[PrayerService] Error syncing prayer times to native: $e');
      }
    }
  }
}
