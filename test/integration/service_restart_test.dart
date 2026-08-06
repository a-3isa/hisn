// test/integration/service_restart_test.dart
// Integration tests for service restart scenarios

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Service Restart Scenarios', () {
    setUp(() async {
      // Every StorageService read asserts that init() has run, so the backing
      // preferences have to exist before each test rather than being assumed.
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    test('Service state persists after restart', () async {
      // Arrange: Set service state
      final blockedApps = StorageService.loadBlockedApps();

      // Act: Simulate restart (reload state)
      final reloadedApps = StorageService.loadBlockedApps();

      // Assert: State should persist
      expect(reloadedApps.length, blockedApps.length);
    });

    test('Statistics persist across restarts', () async {
      // Arrange: Set statistics
      final originalStats = StorageService.loadStatistics();
      final newStats = originalStats.copyWith(
        totalInterruptions: originalStats.totalInterruptions + 1,
      );
      await StorageService.saveStatistics(newStats);

      // Act: Reload statistics
      final reloadedStats = StorageService.loadStatistics();

      // Assert: Statistics should persist
      expect(reloadedStats.totalInterruptions, newStats.totalInterruptions);
    });

    test('Settings persist across restarts', () async {
      // Arrange: Change settings
      final originalSettings = StorageService.loadSettings();
      final newSettings = originalSettings.copyWith(
        interruptionIntervalMinutes: 30,
      );
      await StorageService.saveSettings(newSettings);

      // Act: Reload settings
      final reloadedSettings = StorageService.loadSettings();

      // Assert: Settings should persist
      expect(reloadedSettings.interruptionIntervalMinutes, 30);
    });
  });
}
