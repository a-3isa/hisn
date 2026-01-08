// lib/services/frequency_manager.dart
// Manager for controlling interruption frequency and daily limits

import 'package:flutter/foundation.dart';

import 'storage_service.dart';

/// FrequencyManager controls how often interruptions occur.
///
/// Tracks daily count, enforces limits, and handles daily resets.
class FrequencyManager {
  /// Singleton instance
  static final FrequencyManager _instance = FrequencyManager._internal();
  factory FrequencyManager() => _instance;
  FrequencyManager._internal();

  /// Today's interruption count
  int _todayCount = 0;

  /// Date of last recorded interruption (for reset detection)
  String _lastResetDate = '';

  /// Maximum daily interruptions (0 = unlimited)
  int _dailyLimit = 0;

  /// Initialize the frequency manager
  ///
  /// [dailyLimit] - Maximum interruptions per day (0 for unlimited)
  void initialize(int dailyLimit) {
    _dailyLimit = dailyLimit;
    try {
      _loadTodayCount();
    } catch (e) {
      // Storage not initialized - use defaults (for testing)
      _todayCount = 0;
      _lastResetDate = _getTodayString();
    }
    if (kDebugMode) {
      print(
        '[FrequencyManager] Initialized with limit: $_dailyLimit, today\'s count: $_todayCount',
      );
    }
  }

  /// Update the daily limit
  void updateDailyLimit(int newLimit) {
    _dailyLimit = newLimit;
    if (kDebugMode)
      print('[FrequencyManager] Daily limit updated to: $_dailyLimit');
  }

  /// Check if we should show an interruption
  ///
  /// Returns true if:
  /// - Daily limit is 0 (unlimited)
  /// - Today's count is below the daily limit
  bool shouldInterrupt() {
    // Check if it's a new day and reset if needed
    if (_isNewDay()) {
      _resetDaily();
    }

    // Unlimited mode
    if (_dailyLimit == 0) {
      if (kDebugMode)
        print('[FrequencyManager] Unlimited mode - allowing interrupt');
      return true;
    }

    // Check against limit
    final shouldShow = _todayCount < _dailyLimit;
    if (kDebugMode) {
      print(
        '[FrequencyManager] shouldInterrupt: $shouldShow (count: $_todayCount, limit: $_dailyLimit)',
      );
    }
    return shouldShow;
  }

  /// Record an interruption (increment count)
  Future<void> incrementCount() async {
    // Check for new day first
    if (_isNewDay()) {
      _resetDaily();
    }

    _todayCount++;
    await _saveTodayCount();
    if (kDebugMode)
      print('[FrequencyManager] Count incremented to: $_todayCount');
  }

  /// Check if it's a new day since last reset
  bool _isNewDay() {
    final today = _getTodayString();
    return _lastResetDate != today;
  }

  /// Reset the daily count
  void _resetDaily() {
    _todayCount = 0;
    _lastResetDate = _getTodayString();
    _saveTodayCount();
    if (kDebugMode)
      print('[FrequencyManager] Daily count reset for: $_lastResetDate');
  }

  /// Get today's date as string (YYYY-MM-DD)
  String _getTodayString() {
    return DateTime.now().toIso8601String().split('T')[0];
  }

  /// Load today's count from storage
  void _loadTodayCount() {
    _todayCount = StorageService.getDailyInterruptionCount();
    _lastResetDate = _getTodayString();
  }

  /// Save today's count to storage
  Future<void> _saveTodayCount() async {
    await StorageService.saveDailyInterruptionCount(_todayCount);
  }

  /// Get the number of remaining interruptions
  ///
  /// Returns -1 if unlimited mode.
  int get remainingInterruptions {
    if (_dailyLimit == 0) {
      return -1; // Unlimited
    }
    return (_dailyLimit - _todayCount).clamp(0, _dailyLimit);
  }

  /// Get today's interruption count
  int get todayCount => _todayCount;

  /// Get the current daily limit
  int get dailyLimit => _dailyLimit;

  /// Check if in unlimited mode
  bool get isUnlimited => _dailyLimit == 0;

  /// Get user-friendly status message
  String get statusMessage {
    if (_dailyLimit == 0) {
      return 'Every app open will show content';
    }

    final remaining = remainingInterruptions;
    if (remaining == 0) {
      return 'Daily limit reached';
    } else if (remaining == 1) {
      return '1 remaining today';
    } else {
      return '$remaining remaining today';
    }
  }

  /// Get progress as a fraction (0.0 to 1.0)
  ///
  /// Returns 0.0 if unlimited.
  double get progressFraction {
    if (_dailyLimit == 0) {
      return 0.0;
    }
    return (_todayCount / _dailyLimit).clamp(0.0, 1.0);
  }

  /// Check if daily limit has been reached
  bool get isLimitReached {
    if (_dailyLimit == 0) {
      return false;
    }
    return _todayCount >= _dailyLimit;
  }

  /// Force reset (for testing/debugging)
  Future<void> forceReset() async {
    _todayCount = 0;
    _lastResetDate = _getTodayString();
    await _saveTodayCount();
    if (kDebugMode) print('[FrequencyManager] Forced reset complete');
  }

  /// Synchronous increment for testing
  void incrementCountSync() {
    _todayCount++;
  }

  /// Reset for testing (doesn't persist)
  void resetForTesting() {
    _todayCount = 0;
    _lastResetDate = _getTodayString();
  }
}
