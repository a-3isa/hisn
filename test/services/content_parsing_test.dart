import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

// Copy of ContentItem for test purposes to avoid Flutter deps if possible,
// but we can import the real one if we run as flutter test.
import 'package:hisn/models/content_item.dart';

void main() {
  test('Validates Hisnul Muslim JSON structure and parsing logic', () async {
    final file = File('assets/content/hisnulmuslim.json');
    if (!await file.exists()) {
      fail('assets/content/hisnulmuslim.json not found');
    }

    final jsonString = await file.readAsString();
    final List<dynamic> supplications = jsonDecode(jsonString);

    print('Loaded ${supplications.length} supplications');

    final items = supplications.asMap().entries.map((entry) {
      final index = entry.key;
      final s = entry.value as Map<String, dynamic>;

      // Parsing logic from ContentInitializer
      String category = s['title'] as String;
      if (category.startsWith('Chapter: ')) {
        category = category.substring(9);
      }

      final englishText = s['english'] as String;

      // Determine length logic
      final wordCount = englishText.split(' ').length;
      String length;
      if (wordCount < 15)
        length = 'short';
      else if (wordCount < 40)
        length = 'medium';
      else
        length = 'long';

      return ContentItem(
        id: 'supplication_$index',
        type: 'supplication',
        category: category,
        arabic: s['arabic'] as String?,
        english: englishText,
        reference: s['reference'] as String? ?? 'Hisnul Muslim',
        source: 'Hisnul Muslim',
        length: length,
        tone: 'reflective',
      );
    }).toList();

    expect(items.isNotEmpty, true);
    expect(items.first.type, 'supplication');
    expect(items.first.english, isNotEmpty);

    // Check specific item if possible or just sampling
    if (items.isNotEmpty) {
      print('First item title: ${items.first.category}');
    }
  });
}
