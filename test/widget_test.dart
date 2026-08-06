// test/widget_test.dart
// Basic widget tests for Hesn app

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/utils/constants.dart';
import 'package:hisn/utils/themes.dart';
import 'package:hisn/models/app_settings.dart';
import 'package:hisn/models/blocked_app.dart';
import 'package:hisn/models/user_statistics.dart';
import 'package:hisn/models/content_item.dart';
import 'package:hisn/services/timing_service.dart';

void main() {
  group('Theme Tests', () {
    test('Dark theme has correct primary color', () {
      final theme = AppThemes.darkTheme;
      expect(theme.colorScheme.primary, equals(AppConstants.primaryGreen));
    });

    test('Dark theme has correct secondary color', () {
      final theme = AppThemes.darkTheme;
      expect(theme.colorScheme.secondary, equals(AppConstants.secondaryGold));
    });

    test('Dark theme has correct background color', () {
      final theme = AppThemes.darkTheme;
      expect(
        theme.scaffoldBackgroundColor,
        equals(AppConstants.backgroundDark),
      );
    });
  });

  group('Constants Tests', () {
    test('AppConstants has correct app name', () {
      expect(AppConstants.appName, equals('Hisn'));
      expect(AppConstants.appNameArabic, equals('حصن'));
    });

    test('All content types are defined', () {
      expect(AppConstants.allContentTypes.length, equals(1));
      expect(AppConstants.allContentTypes, contains('quran'));
    });

    test('Praise messages are available', () {
      expect(AppConstants.praiseMessages.length, equals(8));
    });

    test('Alternative activities are available', () {
      // Asserted by shape rather than an exact count: the list is content that
      // gets edited, and a hard-coded length only ever fails for that reason.
      expect(AppConstants.alternativeActivities, isNotEmpty);
      for (final activity in AppConstants.alternativeActivities) {
        expect(activity['title'], isNotNull);
        expect(activity['duration'], isNotNull);
      }
    });
  });

  group('Model Tests', () {
    test('AppSettings can be created and serialized', () {
      final settings = AppSettings.defaults();
      // 0 = the overlay waits for the user. Auto-dismiss is opt-in.
      expect(settings.displayDuration, equals(0));
      expect(settings.language, equals('ar_en'));
      expect(settings.theme, equals('dark'));
      expect(settings.isQuranEnabled, isTrue);
      expect(settings.isAdhkarEnabled, isFalse);

      final json = settings.toJson();
      final restored = AppSettings.fromJson(json);
      expect(restored.displayDuration, equals(settings.displayDuration));
      expect(restored.language, equals(settings.language));
    });

    test('BlockedApp can be created and serialized', () {
      final app = BlockedApp(
        packageName: 'com.test.app',
        appName: 'Test App',
        addedDate: DateTime.now(),
      );
      expect(app.isEnabled, isTrue);

      final json = app.toJson();
      final restored = BlockedApp.fromJson(json);
      expect(restored.packageName, equals(app.packageName));
      expect(restored.appName, equals(app.appName));
    });

    test('UserStatistics can record interruptions', () {
      var stats = UserStatistics.initial();
      expect(stats.totalInterruptions, equals(0));

      stats = stats.recordInterruption(closedApp: true, contentId: 'test1');
      expect(stats.totalInterruptions, equals(1));
      expect(stats.timesClosedApp, equals(1));

      stats = stats.recordInterruption(closedApp: false, contentId: 'test2');
      expect(stats.totalInterruptions, equals(2));
      expect(stats.timesContinued, equals(1));
    });

    test('ContentItem can be created', () {
      final item = ContentItem(
        id: 'test1',
        type: 'quran',
        category: 'morning_motivation',
        arabic: 'بسم الله',
        reference: 'Test 1:1',
        length: 'short',
        tone: 'peaceful',
      );
      expect(item.contentType, equals(ContentType.quran));
      expect(item.contentLength, equals(ContentLength.short));
    });
  });

  group('Service Tests', () {
    test('TimingService returns valid category', () {
      final service = TimingService();
      final category = service.getCurrentTimeCategory();
      expect(category, isNotEmpty);
    });

    test('TimingService returns label with emoji', () {
      final service = TimingService();
      final label = service.getTimeLabel();
      expect(label, isNotEmpty);
      // Should contain an emoji
      expect(label.runes.any((r) => r > 127), isTrue);
    });
  });
}
