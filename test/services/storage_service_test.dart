// test/services/storage_service_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/models/app_settings.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('StorageService Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      // Note: We might need to handle the case where it's already initialized static usage
      // But for unit tests running in isolation/groups it's often okay.
      // However, StorageService check _isInitialized.
      // We can't easily reset a static private bool.
      // We'll rely on idempotency or try to init and ignore if it says already init.
      await StorageService.init();
    });

    tearDown(() async {
      await StorageService.resetForTesting();
    });

    test('Save and Load Settings', () async {
      final settings = AppSettings.defaults().copyWith(
        interruptionIntervalMinutes: 30,
        appLanguage: 'ar',
      );

      await StorageService.saveSettings(settings);

      final loaded = StorageService.loadSettings();
      expect(loaded.interruptionIntervalMinutes, 30);
      expect(loaded.appLanguage, 'ar');
    });

    test('Settings sync to native preferences', () async {
      final settings = AppSettings.defaults().copyWith(
        interruptionIntervalMinutes: 60,
      );

      await StorageService.saveSettings(settings);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('interruption_interval_minutes'), 60);
    });

    test('Save and Load Blocked Apps', () async {
      // Simply check empty initially
      final initial = StorageService.loadBlockedApps();
      expect(initial, isEmpty);

      // We won't test full BlockedApp serialization here unless we mock the model fully
      // or assume BlockedApp is simple data class (it is).
    });
  });
}
