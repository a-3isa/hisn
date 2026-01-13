// tools/split_quran.dart
// Script to split quran.json into individual surah files and generate indexes
// Run with: dart run tools/split_quran.dart

import 'dart:convert';
import 'dart:io';

void main() async {
  print('🚀 Starting JSON content optimization...\n');

  // Read the original quran.json
  final quranFile = File('assets/content/quran.json');
  if (!await quranFile.exists()) {
    print('❌ Error: assets/content/quran.json not found');
    exit(1);
  }

  final quranData = jsonDecode(await quranFile.readAsString()) as List<dynamic>;
  print('📖 Loaded ${quranData.length} surahs from quran.json');

  // Create directories
  await Directory('assets/content/quran').create(recursive: true);
  await Directory('assets/content/index').create(recursive: true);

  // Generate quran index and split files
  await _splitQuranAndGenerateIndex(quranData);

  // Generate supplications index
  await _generateSupplicationsIndex();

  print('\n✅ JSON optimization complete!');
}

Future<void> _splitQuranAndGenerateIndex(List<dynamic> surahs) async {
  final indexData = <String, dynamic>{
    'total_surahs': surahs.length,
    'total_verses': 0,
    'surahs': <Map<String, dynamic>>[],
  };

  int totalVerses = 0;

  for (final surah in surahs) {
    final surahData = surah as Map<String, dynamic>;
    final surahId = surahData['id'] as int;
    final surahName = surahData['name'] as String;
    final transliteration = surahData['transliteration'] as String?;
    final type = surahData['type'] as String?;
    final verses = surahData['verses'] as List<dynamic>? ?? [];
    final verseCount = verses.length;

    totalVerses += verseCount;

    // Add to index (without verses)
    (indexData['surahs'] as List).add({
      'id': surahId,
      'name': surahName,
      'transliteration': transliteration,
      'type': type,
      'total_verses': verseCount,
    });

    // Write individual surah file
    final surahFileName =
        'assets/content/quran/surah_${surahId.toString().padLeft(3, '0')}.json';
    final surahFileContent = {
      'id': surahId,
      'name': surahName,
      'transliteration': transliteration,
      'type': type,
      'total_verses': verseCount,
      'verses': verses,
    };

    await File(surahFileName).writeAsString(
      const JsonEncoder.withIndent('  ').convert(surahFileContent),
    );
    print('  📄 Created $surahFileName ($verseCount verses)');
  }

  indexData['total_verses'] = totalVerses;

  // Write quran index
  await File(
    'assets/content/index/quran_index.json',
  ).writeAsString(const JsonEncoder.withIndent('  ').convert(indexData));
  print('\n📋 Created quran_index.json ($totalVerses total verses)');
}

Future<void> _generateSupplicationsIndex() async {
  final hisnFile = File('assets/content/hisnulmuslim.json');
  if (!await hisnFile.exists()) {
    print('⚠️ Warning: hisnulmuslim.json not found, skipping index');
    return;
  }

  final data = jsonDecode(await hisnFile.readAsString());

  // hisnulmuslim.json is an array of objects with 'text' arrays
  if (data is List) {
    final indexData = <String, dynamic>{
      'total_categories': data.length,
      'total_items': 0,
      'categories': <Map<String, dynamic>>[],
    };

    int totalItems = 0;

    for (int i = 0; i < data.length; i++) {
      final category = data[i] as Map<String, dynamic>;
      final texts = category['text'] as List<dynamic>? ?? [];
      totalItems += texts.length;

      (indexData['categories'] as List).add({
        'id': i,
        'item_count': texts.length,
        'first_text_preview': texts.isNotEmpty
            ? (texts[0] as String).substring(
                0,
                (texts[0] as String).length > 50
                    ? 50
                    : (texts[0] as String).length,
              )
            : '',
      });
    }

    indexData['total_items'] = totalItems;

    await File(
      'assets/content/index/supplications_index.json',
    ).writeAsString(const JsonEncoder.withIndent('  ').convert(indexData));
    print('📋 Created supplications_index.json ($totalItems total items)');
  }
}
