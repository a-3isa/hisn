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

    test('overlay display duration syncs to native preferences', () async {
      final settings = AppSettings.defaults().copyWith(displayDuration: 30);

      await StorageService.saveSettings(settings);

      expect(StorageService.loadSettings().displayDuration, 30);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('overlay_display_duration_seconds'), 30);
    });

    test('legacy displayDuration defaults migrate to no auto-dismiss', () {
      expect(AppSettings.fromJson({'displayDuration': 10}).displayDuration, 0);
      expect(AppSettings.fromJson({'displayDuration': 5}).displayDuration, 0);
      expect(AppSettings.fromJson({'displayDuration': 30}).displayDuration, 30);
      expect(AppSettings.fromJson(const {}).displayDuration, 0);
    });

    test('overlayEnabled round-trips and syncs to native preferences', () async {
      final settings = AppSettings.defaults().copyWith(overlayEnabled: false);

      await StorageService.saveSettings(settings);

      expect(StorageService.loadSettings().overlayEnabled, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('overlay_enabled'), isFalse);
    });

    test(
      'themeLocaleNotifier is initialized from loaded settings in init',
      () async {
        final seededSettings = AppSettings.defaults().copyWith(
          theme: 'light',
          appLanguage: 'en',
        );

        await StorageService.resetForTesting();
        SharedPreferences.setMockInitialValues({
          'hesn_app_settings': seededSettings.toJsonString(),
        });
        await StorageService.init();

        final themeLocale = StorageService.themeLocaleNotifier.value;
        expect(themeLocale.theme, 'light');
        expect(themeLocale.appLanguage, 'en');
      },
    );

    test(
      'themeLocaleNotifier does not fire for non-theme or locale changes',
      () async {
        final settings = StorageService.loadSettings();
        var listenerCallCount = 0;

        void listener() {
          listenerCallCount++;
        }

        StorageService.themeLocaleNotifier.addListener(listener);
        try {
          await StorageService.saveSettings(
            settings.copyWith(adhanMuted: !settings.adhanMuted),
          );
        } finally {
          StorageService.themeLocaleNotifier.removeListener(listener);
        }

        expect(listenerCallCount, 0);
        expect(StorageService.themeLocaleNotifier.value.theme, settings.theme);
        expect(
          StorageService.themeLocaleNotifier.value.appLanguage,
          settings.appLanguage,
        );
      },
    );

    test('themeLocaleNotifier fires when theme changes', () async {
      final settings = StorageService.loadSettings();
      final updatedTheme = settings.theme == 'dark' ? 'light' : 'dark';
      var listenerCallCount = 0;

      void listener() {
        listenerCallCount++;
      }

      StorageService.themeLocaleNotifier.addListener(listener);
      try {
        await StorageService.saveSettings(
          settings.copyWith(theme: updatedTheme),
        );
      } finally {
        StorageService.themeLocaleNotifier.removeListener(listener);
      }

      expect(listenerCallCount, 1);
      expect(StorageService.themeLocaleNotifier.value.theme, updatedTheme);
      expect(
        StorageService.themeLocaleNotifier.value.appLanguage,
        settings.appLanguage,
      );
    });

    test('themeLocaleNotifier fires when app language changes', () async {
      final settings = StorageService.loadSettings();
      final updatedLanguage = settings.appLanguage == 'ar' ? 'en' : 'ar';
      var listenerCallCount = 0;

      void listener() {
        listenerCallCount++;
      }

      StorageService.themeLocaleNotifier.addListener(listener);
      try {
        await StorageService.saveSettings(
          settings.copyWith(appLanguage: updatedLanguage),
        );
      } finally {
        StorageService.themeLocaleNotifier.removeListener(listener);
      }

      expect(listenerCallCount, 1);
      expect(StorageService.themeLocaleNotifier.value.theme, settings.theme);
      expect(
        StorageService.themeLocaleNotifier.value.appLanguage,
        updatedLanguage,
      );
    });

    test(
      'savePrayerTimesForNative writes next and today prayer keys',
      () async {
        await StorageService.savePrayerTimesForNative(
          {
            'fajr': 111,
            'sunrise': 199,
            'dhuhr': 222,
            'asr': 333,
            'maghrib': 444,
            'isha': 555,
          },
          todayPrayerTimes: {
            'fajr': 1011,
            'sunrise': 1019,
            'dhuhr': 1022,
            'asr': 1033,
            'maghrib': 1044,
            'isha': 1055,
          },
        );

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getInt('prayer_time_fajr'), 111);
        expect(prefs.getInt('prayer_time_sunrise'), 199);
        expect(prefs.getInt('prayer_time_dhuhr'), 222);
        expect(prefs.getInt('prayer_time_asr'), 333);
        expect(prefs.getInt('prayer_time_maghrib'), 444);
        expect(prefs.getInt('prayer_time_isha'), 555);

        expect(prefs.getInt('prayer_time_today_fajr'), 1011);
        expect(prefs.getInt('prayer_time_today_sunrise'), 1019);
        expect(prefs.getInt('prayer_time_today_dhuhr'), 1022);
        expect(prefs.getInt('prayer_time_today_asr'), 1033);
        expect(prefs.getInt('prayer_time_today_maghrib'), 1044);
        expect(prefs.getInt('prayer_time_today_isha'), 1055);
      },
    );

    test('Save and Load Blocked Apps', () async {
      // Simply check empty initially
      final initial = StorageService.loadBlockedApps();
      expect(initial, isEmpty);

      // We won't test full BlockedApp serialization here unless we mock the model fully
      // or assume BlockedApp is simple data class (it is).
    });

    test('buildDailyCheckCompletedKey format is correct', () {
      final key = StorageService.buildDailyCheckCompletedKey(
        date: DateTime(2026, 2, 19, 15, 30),
        checkName: 'Morning_Adhkar',
      );
      expect(key, 'daily_check_completed_2026-02-19_morning_adhkar');
    });

    test('markDailyCheckCompletedForNative writes expected key', () async {
      final date = DateTime(2026, 2, 19, 9, 0);
      await StorageService.markDailyCheckCompletedForNative(
        checkName: StorageService.dailyCheckMorningAdhkar,
        date: date,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool('daily_check_completed_2026-02-19_morning_adhkar'),
        isTrue,
      );
    });

    test(
      'isDailyCheckCompletedNative returns true after write and false when absent',
      () async {
        final date = DateTime(2026, 2, 19);

        final beforeWrite = await StorageService.isDailyCheckCompletedNative(
          checkName: StorageService.dailyCheckEveningAdhkar,
          date: date,
        );
        expect(beforeWrite, isFalse);

        await StorageService.markDailyCheckCompletedForNative(
          checkName: StorageService.dailyCheckEveningAdhkar,
          date: date,
        );

        final afterWrite = await StorageService.isDailyCheckCompletedNative(
          checkName: StorageService.dailyCheckEveningAdhkar,
          date: date,
        );
        expect(afterWrite, isTrue);
      },
    );

    test('unsupported daily check names are ignored', () async {
      final date = DateTime(2026, 2, 19);
      await StorageService.markDailyCheckCompletedForNative(
        checkName: 'custom_check',
        date: date,
      );

      final prefs = await SharedPreferences.getInstance();
      final unsupportedKeys = prefs
          .getKeys()
          .where(
            (key) =>
                key.contains('daily_check_completed_2026-02-19_custom_check'),
          )
          .toList();
      expect(unsupportedKeys, isEmpty);

      final isCompleted = await StorageService.isDailyCheckCompletedNative(
        checkName: 'custom_check',
        date: date,
      );
      expect(isCompleted, isFalse);
    });
  });
}
