// lib/services/frequency_manager.dart
// Manager for controlling interruption frequency based on time intervals

import 'package:flutter/foundation.dart';
import 'storage_service.dart';

/// FrequencyManager controls how often interruptions occur.
///
/// T049: Reads interruption_interval_minutes via initialize/updateInterval
/// and applies to overlay timing (shouldInterrupt).
class FrequencyManager {
  /// Singleton instance
  static final FrequencyManager _instance = FrequencyManager._internal();
  factory FrequencyManager() => _instance;
  FrequencyManager._internal();

  /// Initialization state tracking
  bool _isInitialized = false;

  /// Check if frequency manager is initialized
  bool get isInitialized => _isInitialized;

  /// Time of last interruption
  DateTime? _lastInterruptionTime;

  /// Minimum interval between interruptions in minutes (0 = always)
  int _intervalMinutes = 0;

  /// Today's interruption count (kept for statistics only)
  int _todayCount = 0;
  String _lastResetDate = '';

  /// Initialize the frequency manager
  /// [intervalMinutes] - Minimum minutes between interruptions
  void initialize(int intervalMinutes) {
    _intervalMinutes = intervalMinutes;

    if (!_isInitialized) {
      // Load state from storage
      try {
        _loadState();
      } catch (e) {
        // Storage not initialized - use defaults (for testing)
        if (kDebugMode) {
          print('[FrequencyManager] Storage not init, using defaults: $e');
        }
        _todayCount = 0;
        _lastResetDate = _getTodayString();
      }
      _isInitialized = true;
    } else {
      if (kDebugMode) {
        print('[FrequencyManager] Updated interval to: $_intervalMinutes min');
      }
    }
  }

  /// Update the interruption interval
  void updateInterval(int newIntervalMinutes) {
    _intervalMinutes = newIntervalMinutes;
    if (kDebugMode) {
      print('[FrequencyManager] Interval updated to: $_intervalMinutes min');
    }
  }

  // Legacy method support
  void updateDailyLimit(int limit) {
    // No-op or map if needed, but we should switch callers to updateInterval
  }

  /// Check if we should show an interruption
  ///
  /// Returns true if:
  /// - Interval is 0 (always)
  /// - Enough time has passed since last interruption
  bool shouldInterrupt() {
    // Check if it's a new day and reset stats if needed
    if (_isNewDay()) {
      _resetDailyStats();
    }

    // Safety check: Prevent re-triggering within 10 seconds
    // This avoids spamming if apps are switched quickly, even in "Always" mode
    if (_lastInterruptionTime != null) {
      final difference = DateTime.now().difference(_lastInterruptionTime!);
      if (difference.inSeconds < 10) {
        if (kDebugMode) {
          print(
            '[FrequencyManager] ⚠️ Throttled: Only ${difference.inSeconds}s since last interruption',
          );
        }
        return false;
      }
    }

    // Always interrupt mode
    if (_intervalMinutes == 0) {
      if (kDebugMode) {
        print('[FrequencyManager] Interval is 0 - allowing interrupt');
      }
      return true;
    }

    // First time ever?
    if (_lastInterruptionTime == null) {
      return true;
    }

    // Check time difference
    final now = DateTime.now();
    final difference = now.difference(_lastInterruptionTime!);
    final shouldShow = difference.inMinutes >= _intervalMinutes;

    if (kDebugMode) {
      print(
        '[FrequencyManager] shouldInterrupt: $shouldShow '
        '(last: $_lastInterruptionTime, elapsed: ${difference.inMinutes}m, required: ${_intervalMinutes}m)',
      );
    }
    return shouldShow;
  }

  /// Record an interruption
  Future<void> recordInterruption() async {
    final now = DateTime.now();
    _lastInterruptionTime = now;

    // Update daily stats
    if (_isNewDay()) {
      _resetDailyStats();
    }
    _todayCount++;

    await _saveState();

    if (kDebugMode) {
      print(
        '[FrequencyManager] Interruption recorded at $now (Today count: $_todayCount)',
      );
    }
  }

  // Legacy alias
  Future<void> incrementCount() async {
    await recordInterruption();
  }

  /// Check if it's a new day since last reset
  bool _isNewDay() {
    final today = _getTodayString();
    return _lastResetDate != today;
  }

  /// Reset the daily stats
  void _resetDailyStats() {
    _todayCount = 0;
    _lastResetDate = _getTodayString();
    _saveState(); // Don't await to avoid blocking
  }

  /// Get today's date as string (YYYY-MM-DD)
  String _getTodayString() {
    return DateTime.now().toIso8601String().split('T')[0];
  }

  /// Load state from storage
  void _loadState() {
    // Load last interruption time from storage
    _lastInterruptionTime = StorageService.loadLastInterruptionTime();

    // Load daily count for stats
    _todayCount = StorageService.getDailyInterruptionCount();
    _lastResetDate = _getTodayString();

    if (kDebugMode) {
      print(
        '[FrequencyManager] Loaded state: lastInterruption=$_lastInterruptionTime, todayCount=$_todayCount',
      );
    }
  }

  /// Save state to storage
  Future<void> _saveState() async {
    try {
      await StorageService.saveDailyInterruptionCount(_todayCount);
      // Persist last interruption time for cross-restart continuity
      if (_lastInterruptionTime != null) {
        await StorageService.saveLastInterruptionTime(_lastInterruptionTime!);
      }
    } catch (e) {
      if (kDebugMode) {
        print('[FrequencyManager] Failed to save state: $e');
      }
    }
  }

  /// Get user-friendly status message
  String get statusMessage {
    if (_intervalMinutes == 0) {
      return 'Active on every app open';
    }

    if (_lastInterruptionTime == null) {
      return 'Next app open will trigger content';
    }

    final now = DateTime.now();
    final difference = now.difference(_lastInterruptionTime!);
    final remainingMinutes = _intervalMinutes - difference.inMinutes;

    if (remainingMinutes <= 0) {
      return 'Ready for next interruption';
    } else {
      return 'Next interruption in ~$remainingMinutes min';
    }
  }

  /// Get current interval
  int get intervalMinutes => _intervalMinutes;

  /// Get time of last interruption
  DateTime? get lastInterruptionTime => _lastInterruptionTime;

  /// Reset for testing
  void resetForTesting() {
    _lastInterruptionTime = null;
    _todayCount = 0;
    _lastResetDate = _getTodayString();
  }
}
