// test/models/content_item_test.dart
// Tests for ContentItem model

import 'package:flutter_test/flutter_test.dart';
import 'package:hisn/models/content_item.dart';

void main() {
  group('ContentItem Model Tests', () {
    test('Should create ContentItem from JSON', () {
      final json = {
        'id': 'test_1',
        'type': 'quran',
        'category': 'morning_motivation',
        'arabic': 'Test Arabic Text',
        'transliteration': 'Test Transliteration',
        'english': 'Test English Translation',
        'reference': 'Test 1:1',
        'source': 'Test Source',
        'length': 'short',
        'tone': 'encouraging',
      };

      final item = ContentItem.fromJson(json);

      expect(item.id, 'test_1');
      expect(item.type, 'quran');
      expect(item.category, 'morning_motivation');
      expect(item.arabic, 'Test Arabic Text');
      expect(item.transliteration, 'Test Transliteration');
      expect(item.english, 'Test English Translation');
      expect(item.reference, 'Test 1:1');
      expect(item.source, 'Test Source');
      expect(item.length, 'short');
      expect(item.tone, 'encouraging');
    });

    test('Should convert ContentItem to JSON', () {
      final item = ContentItem(
        id: 'test_2',
        type: 'quran',
        category: 'morning_motivation',
        arabic: 'Arabic',
        english: 'English',
        reference: 'Ref 1:1',
        length: 'short',
        tone: 'encouraging',
      );

      final json = item.toJson();

      expect(json['id'], 'test_2');
      expect(json['type'], 'quran');
      expect(json['category'], 'morning_motivation');
      expect(json['arabic'], 'Arabic');
      expect(json['english'], 'English');
      expect(json['reference'], 'Ref 1:1');
    });

    test('Should handle null optional fields gracefully', () {
      final item = ContentItem(
        id: 'test_3',
        type: 'wisdom',
        category: 'night_peace',
        english: 'Test quote',
        reference: 'Marcus Aurelius',
        length: 'short',
        tone: 'reflective',
      );

      expect(item.arabic, isNull);
      expect(item.transliteration, isNull);
      expect(item.source, isNull);
    });

    test('Should create ContentItem with all optional fields', () {
      final item = ContentItem(
        id: 'test_4',
        type: 'hadith',
        category: 'afternoon_perseverance',
        arabic: 'Arabic text',
        transliteration: 'Transliteration',
        english: 'English translation',
        reference: 'Bukhari 1',
        source: 'Sahih Bukhari',
        length: 'medium',
        tone: 'motivational',
      );

      expect(item.id, 'test_4');
      expect(item.arabic, isNotNull);
      expect(item.transliteration, isNotNull);
      expect(item.reference, isNotNull);
      expect(item.source, isNotNull);
    });

    test('Should correctly identify content types', () {
      final quran = ContentItem(
        id: 'q1',
        type: 'quran',
        category: 'morning',
        english: 'Test',
        reference: 'Al-Baqarah 2:255',
        length: 'short',
        tone: 'peaceful',
      );

      final hadith = ContentItem(
        id: 'h1',
        type: 'hadith',
        category: 'morning',
        english: 'Test',
        reference: 'Bukhari 1',
        length: 'short',
        tone: 'peaceful',
      );

      final wisdom = ContentItem(
        id: 'w1',
        type: 'wisdom',
        category: 'morning',
        english: 'Test',
        reference: 'Seneca',
        length: 'short',
        tone: 'peaceful',
      );

      expect(quran.type, 'quran');
      expect(hadith.type, 'hadith');
      expect(wisdom.type, 'wisdom');
    });

    test('Should provide default values for missing JSON fields', () {
      final json = {
        'id': 'test_5',
        'type': 'wisdom',
        'category': 'evening_gratitude',
        'english': 'A wise quote',
        'reference': 'Unknown',
      };

      final item = ContentItem.fromJson(json);

      expect(item.length, 'medium'); // default
      expect(item.tone, 'reflective'); // default
    });
  });
}
