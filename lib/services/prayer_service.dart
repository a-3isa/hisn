// lib/services/prayer_service.dart
// Prayer service for calculating prayer times and managing prayer tracking

import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:adhan/adhan.dart';
import 'package:hijri/hijri_calendar.dart';

import '../models/prayer_time_settings.dart';
import '../models/prayer_record.dart';
import 'storage_service.dart';
import '../utils/error_handler.dart';

/// PrayerService manages prayer times calculation and prayer tracking.
///
/// **Purpose:**
/// Calculates accurate prayer times based on user's location and preferences,
/// and tracks prayer completion for statistics.
///
/// **Architecture:**
/// - Singleton pattern ensures consistent prayer time calculations
/// - Uses adhan package for accurate calculations
/// - Syncs prayer times to native code for adhan notifications
/// - Tracks prayer completion in SharedPreferences
///
/// **Calculation Methods:**
/// - Supports multiple calculation methods (North America, Muslim World League, etc.)
/// - Uses user's latitude/longitude for accuracy
/// - Handles timezone and daylight saving time
///
/// **Features:**
/// - Get today's prayer times
/// - Get prayer times for specific dates
/// - Track prayer completion
/// - Sync to native for adhan scheduling
/// - Support for different calculation methods
///
/// **This service uses the adhan package to calculate prayer times based on
/// user's location and preferences, and tracks prayer completion.**
///
/// T050: Recalculates on location/calculation method change—loads fresh
/// settings via loadPrayerSettings each time; PrayerServiceHelper.updatePrayerSettings
/// triggers sync and scheduler restart when settings change.
class PrayerService {
  // Singleton instance
  static final PrayerService _instance = PrayerService._internal();
  factory PrayerService() => _instance;
  PrayerService._internal();

  /// Platform channel for native communication
  static const MethodChannel _channel = MethodChannel('com.ahmed.app/prayer');

  /// Get today's prayer times based on user settings
  Future<PrayerTimes?> getTodayPrayerTimes() async {
    try {
      final settings = StorageService.loadPrayerSettings();

      if (!settings.enabled) {
        ErrorHandler.logInfo('PrayerService: Prayer tracking not enabled');
        return null;
      }

      final coordinates = Coordinates(settings.latitude, settings.longitude);
      final params = _getCalculationParameters(settings);
      final prayerTimes = PrayerTimes.today(coordinates, params);

      return prayerTimes;
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'PrayerService: Error calculating prayer times',
          error: e,
        );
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
        ErrorHandler.logError(
          'PrayerService: Error calculating prayer times for date',
          error: e,
        );
      }
      return null;
    }
  }

  /// Get calculation parameters based on user settings.
  ///
  /// Supports all 12 adhan library methods and applies highLatitudeRule.
  /// For umm_al_qura during Ramadan, adds the standard +30 min Isha offset
  /// used by the Saudi authority.
  CalculationParameters _getCalculationParameters(PrayerTimeSettings settings) {
    CalculationParameters params;

    switch (settings.calculationMethod) {
      case 'north_america':
        params = CalculationMethod.north_america.getParameters();
      case 'muslim_world_league':
        params = CalculationMethod.muslim_world_league.getParameters();
      case 'karachi':
        params = CalculationMethod.karachi.getParameters();
      case 'dubai':
        params = CalculationMethod.dubai.getParameters();
      case 'kuwait':
        params = CalculationMethod.kuwait.getParameters();
      case 'umm_al_qura':
        params = CalculationMethod.umm_al_qura.getParameters();
        // During Ramadan, Umm al-Qura extends Isha by 30 minutes.
        if (_isRamadan()) {
          params.adjustments.isha = 30;
        }
      case 'qatar':
        params = CalculationMethod.qatar.getParameters();
      case 'singapore':
        params = CalculationMethod.singapore.getParameters();
      case 'moon_sighting_committee':
        params = CalculationMethod.moon_sighting_committee.getParameters();
      case 'turkey':
        params = CalculationMethod.turkey.getParameters();
      case 'tehran':
        params = CalculationMethod.tehran.getParameters();
      case 'egyptian':
      default:
        params = CalculationMethod.egyptian.getParameters();
    }

    params.madhab = settings.madhab == 'hanafi' ? Madhab.hanafi : Madhab.shafi;

    // Apply high-latitude rule — critical for users above ~48°N.
    switch (settings.highLatitudeRule) {
      case 'seventh_of_the_night':
        params.highLatitudeRule = HighLatitudeRule.seventh_of_the_night;
      case 'twilight_angle':
        params.highLatitudeRule = HighLatitudeRule.twilight_angle;
      case 'middle_of_the_night':
      default:
        params.highLatitudeRule = HighLatitudeRule.middle_of_the_night;
    }

    return params;
  }

  bool _isRamadan() {
    final hijri = HijriCalendar.now();
    return hijri.hMonth == 9;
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
        ErrorHandler.logInfo(
          'PrayerService: Prayer marked as completed: ${prayerName.displayName}',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'PrayerService: Error marking prayer as completed',
          error: e,
        );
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
          ErrorHandler.logInfo(
            'PrayerService: Syncing native completion to local Hive: ${prayerName.name}',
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

      await StorageService.savePrayerTimesForNative(
        {
          'fajr': getNextTime(todayPrayerTimes.fajr, tomorrowPrayerTimes?.fajr),
          'sunrise': getNextTime(
            todayPrayerTimes.sunrise,
            tomorrowPrayerTimes?.sunrise,
          ),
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
        },
        todayPrayerTimes: {
          'fajr': todayPrayerTimes.fajr.millisecondsSinceEpoch,
          'sunrise': todayPrayerTimes.sunrise.millisecondsSinceEpoch,
          'dhuhr': todayPrayerTimes.dhuhr.millisecondsSinceEpoch,
          'asr': todayPrayerTimes.asr.millisecondsSinceEpoch,
          'maghrib': todayPrayerTimes.maghrib.millisecondsSinceEpoch,
          'isha': todayPrayerTimes.isha.millisecondsSinceEpoch,
        },
      );

      final settings = StorageService.loadPrayerSettings();
      final nextFajr = getNextTime(todayPrayerTimes.fajr, tomorrowPrayerTimes?.fajr);
      final nextSunrise = getNextTime(todayPrayerTimes.sunrise, tomorrowPrayerTimes?.sunrise);
      final nextDhuhr = getNextTime(todayPrayerTimes.dhuhr, tomorrowPrayerTimes?.dhuhr);
      final nextAsr = getNextTime(todayPrayerTimes.asr, tomorrowPrayerTimes?.asr);
      final nextMaghrib = getNextTime(todayPrayerTimes.maghrib, tomorrowPrayerTimes?.maghrib);
      final nextIsha = getNextTime(todayPrayerTimes.isha, tomorrowPrayerTimes?.isha);
      try {
        await _channel.invokeMethod('syncWidgetData', {
          'fajr': todayPrayerTimes.fajr.millisecondsSinceEpoch,
          'sunrise': todayPrayerTimes.sunrise.millisecondsSinceEpoch,
          'dhuhr': todayPrayerTimes.dhuhr.millisecondsSinceEpoch,
          'asr': todayPrayerTimes.asr.millisecondsSinceEpoch,
          'maghrib': todayPrayerTimes.maghrib.millisecondsSinceEpoch,
          'isha': todayPrayerTimes.isha.millisecondsSinceEpoch,
          'next_fajr': nextFajr,
          'next_sunrise': nextSunrise,
          'next_dhuhr': nextDhuhr,
          'next_asr': nextAsr,
          'next_maghrib': nextMaghrib,
          'next_isha': nextIsha,
          'enabled': settings.enabled,
        });
      } catch (_) {}

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'PrayerService: Prayer times synced to native storage (Next Occurrences)',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'PrayerService: Error syncing prayer times to native',
          error: e,
        );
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
        ErrorHandler.logError(
          'PrayerService: Error checking service status',
          error: e,
        );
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
        ErrorHandler.logInfo('PrayerService: Started native prayer scheduler');
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'PrayerService: Error starting prayer scheduler',
          error: e,
        );
      }
    }
  }

  /// Trigger a test Adhan immediately (Debug/Test purpose)
  Future<void> testAdhan() async {
    try {
      await _channel.invokeMethod('testAdhan');
      if (kDebugMode) {
        ErrorHandler.logInfo('PrayerService: Triggered test Adhan');
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'PrayerService: Error triggering test Adhan',
          error: e,
        );
      }
    }
  }
}
