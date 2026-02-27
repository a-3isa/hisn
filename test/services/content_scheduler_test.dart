// test/services/content_scheduler_test.dart
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/models/app_settings.dart';
import 'package:hisn/models/content_item.dart';
import 'package:hisn/services/content_manager.dart';
import 'package:hisn/services/content_scheduler.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ContentScheduler', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await StorageService.init();
      ContentManager().clearContent();
      ContentScheduler().resetForTesting();
    });

    tearDown(() async {
      ContentManager().clearContent();
      ContentScheduler().resetForTesting();
      await StorageService.resetForTesting();
    });

    test('hasScheduledContent returns false when nothing scheduled', () {
      final scheduler = ContentScheduler();
      expect(scheduler.hasScheduledContent(), false);
    });

    test(
      'scheduleNextContent(force: true) completes without throwing',
      () async {
        final scheduler = ContentScheduler();
        await expectLater(
          scheduler.scheduleNextContent(force: true),
          completes,
        );
      },
    );

    test('refillOnly does not mutate Quran cursor keys', () async {
      SharedPreferences.setMockInitialValues({
        'flutter.quran_content_index': 17,
        'flutter.quran_last_displayed_index': 16,
      });
      await StorageService.resetForTesting();
      await StorageService.init();

      final scheduler = ContentScheduler();
      await scheduler.scheduleNextContent(force: true, refillOnly: true);

      expect(StorageService.getQuranPrefetchIndex(), 17);
      expect(StorageService.getLastDisplayedQuranIndex(), 16);
    });

    test('advanceQuranPositionOnce remains a no-op', () async {
      SharedPreferences.setMockInitialValues({
        'flutter.quran_content_index': 42,
        'flutter.quran_last_displayed_index': 41,
      });
      await StorageService.resetForTesting();
      await StorageService.init();

      final scheduler = ContentScheduler();
      await scheduler.advanceQuranPositionOnce(2, 255);

      expect(StorageService.getQuranPrefetchIndex(), 42);
      expect(StorageService.getLastDisplayedQuranIndex(), 41);
    });

    test('_recentlyShown refreshes between calls', () async {
      final scheduler = ContentScheduler();
      ContentManager().setContent([
        _testContent('content_a'),
        _testContent('content_b'),
      ]);

      await StorageService.saveSettings(
        AppSettings.defaults().copyWith(contentPreferences: const []),
      );
      await StorageService.saveRecentlyShownIds(['content_a']);

      await scheduler.scheduleNextContent(force: true);
      final firstScheduled = StorageService.getNextScheduledContent();
      expect(firstScheduled, isNotNull);
      expect(firstScheduled!.id, 'content_b');

      // Simulate native code adding the last shown ID to SharedPreferences.
      await StorageService.addToRecentlyShownIds('content_b');

      await scheduler.scheduleNextContent(force: true);
      final secondScheduled = StorageService.getNextScheduledContent();
      expect(secondScheduled, isNotNull);
      expect(secondScheduled!.id, isNot('content_b'));
    });

    group('content type filtering in fallback path', () {
      ContentItem _quranItem(String id) => ContentItem(
            id: id,
            type: 'quran',
            category: 'quran',
            arabic: 'بسم الله',
            reference: 'Al-Fatiha',
            length: 'short',
            tone: 'peaceful',
          );

      ContentItem _adhkarItem(String id) => ContentItem(
            id: id,
            type: 'adhkar',
            category: 'adhkar',
            arabic: 'سبحان الله',
            reference: 'Hisnul Muslim',
            length: 'short',
            tone: 'peaceful',
          );

      test('quran only: fallback pool excludes adhkar', () async {
        final scheduler = ContentScheduler();
        scheduler.setRandomForTesting(_SequenceRandom(const [true]));

        ContentManager().setContent([
          _quranItem('q_1'),
          _adhkarItem('a_1'),
        ]);
        await StorageService.saveSettings(
          AppSettings.defaults().copyWith(contentPreferences: const ['quran']),
        );

        await scheduler.scheduleNextContent(force: true);
        final scheduled = StorageService.getNextScheduledContent();
        expect(scheduled, isNotNull);
        expect(scheduled!.type, 'quran');
      });

      test('adhkar only: fallback pool excludes quran', () async {
        final scheduler = ContentScheduler();
        scheduler.setRandomForTesting(_SequenceRandom(const [false]));

        ContentManager().setContent([
          _quranItem('q_1'),
          _adhkarItem('a_1'),
        ]);
        await StorageService.saveSettings(
          AppSettings.defaults()
              .copyWith(contentPreferences: const ['adhkar']),
        );

        await scheduler.scheduleNextContent(force: true);
        final scheduled = StorageService.getNextScheduledContent();
        expect(scheduled, isNotNull);
        expect(scheduled!.type, 'adhkar');
      });

      test('both enabled: either type may appear in fallback', () async {
        final scheduler = ContentScheduler();
        ContentManager().setContent([
          _quranItem('q_1'),
          _adhkarItem('a_1'),
        ]);
        await StorageService.saveSettings(
          AppSettings.defaults()
              .copyWith(contentPreferences: const ['quran', 'adhkar']),
        );

        await scheduler.scheduleNextContent(force: true);
        final scheduled = StorageService.getNextScheduledContent();
        expect(scheduled, isNotNull);
      });

      test(
          'quran only but no quran in pool: falls back to adhkar from full pool',
          () async {
        final scheduler = ContentScheduler();
        scheduler.setRandomForTesting(_SequenceRandom(const [true]));

        ContentManager().setContent([
          _adhkarItem('a_1'),
          _adhkarItem('a_2'),
        ]);
        await StorageService.saveSettings(
          AppSettings.defaults().copyWith(contentPreferences: const ['quran']),
        );

        await scheduler.scheduleNextContent(force: true);
        final scheduled = StorageService.getNextScheduledContent();
        expect(scheduled, isNotNull);
        expect(scheduled!.type, 'adhkar');
      });
    });

    test('coin flip is not always the same', () async {
      final scheduler = ContentScheduler();
      final random = _SequenceRandom(const [true, false]);
      scheduler.setRandomForTesting(random);

      ContentManager().setContent([
        _testContent('content_a'),
        _testContent('content_b'),
      ]);
      await StorageService.saveSettings(
        AppSettings.defaults().copyWith(contentPreferences: const []),
      );

      for (int i = 0; i < 20; i++) {
        await scheduler.scheduleNextContent(force: true);
      }

      expect(random.valuesSeen.length, 20);
      expect(random.valuesSeen.contains(true), isTrue);
      expect(random.valuesSeen.contains(false), isTrue);
    });
  });
}

ContentItem _testContent(String id) {
  return ContentItem(
    id: id,
    type: 'adhkar',
    category: 'test',
    arabic: 'test',
    reference: 'test',
    length: 'short',
    tone: 'peaceful',
  );
}

class _SequenceRandom implements Random {
  _SequenceRandom(this._sequence) : assert(_sequence.isNotEmpty);

  final List<bool> _sequence;
  final List<bool> valuesSeen = [];
  int _index = 0;

  @override
  bool nextBool() {
    final value = _sequence[_index % _sequence.length];
    _index++;
    valuesSeen.add(value);
    return value;
  }

  @override
  double nextDouble() => 0.5;

  @override
  int nextInt(int max) => 0;
}
