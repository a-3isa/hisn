// lib/services/api_service.dart
// API service for fetching content from external sources

import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import '../utils/error_handler.dart';

import '../models/content_item.dart';

/// ApiService fetches Islamic content from external APIs.
class ApiService {
  // Quran API
  static const String quranApiBase = 'https://api.alquran.cloud/v1';

  // Hadith API
  static const String hadithApiBase =
      'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1';

  // Quotes API
  static const String quotesApi = 'https://type.fit/api/quotes';

  // HTTP client with timeout
  final http.Client _client = http.Client();
  static const timeout = Duration(seconds: 30);

  final Random _random = Random();

  /// Fetch a specific Quran verse by reference
  /// Example: ayahRef = "94:5" or "2:255"
  Future<ContentItem?> fetchQuranVerse({
    required String ayahRef,
    required String category,
    required String timeCategory,
    String? note,
  }) async {
    try {
      final response = await _client
          .get(
            Uri.parse(
              '$quranApiBase/ayah/$ayahRef/editions/quran-uthmani,en.asad',
            ),
          )
          .timeout(timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final dataMap = data as Map<String, dynamic>;
        final dataList = dataMap['data'] as List;

        if (dataList.length >= 2) {
          final arabicData = dataList[0] as Map<String, dynamic>;
          final englishData = dataList[1] as Map<String, dynamic>;

          final surah = arabicData['surah'] as Map<String, dynamic>;
          final surahNumber = surah['number'];
          final verseNumber = arabicData['numberInSurah'];

          return ContentItem(
            id: 'quran_${ayahRef.replaceAll(':', '_').replaceAll('-', '_')}',
            type: 'quran',
            category: timeCategory,
            arabic: arabicData['text'] as String,
            reference: '${surah['englishName']} $surahNumber:$verseNumber',
            source: note ?? 'Quran $surahNumber:$verseNumber',
            length: _determineLength(englishData['text'] as String),
            tone: category,
          );
        }
      }
    } catch (e) {
      ErrorHandler.logError(
        '[ApiService] Error fetching Quran verse $ayahRef: $e',
        error: e,
      );
    }
    return null;
  }

  /// Fetch multiple Quran verses from a list of references
  Future<List<ContentItem>> fetchQuranVerses(
    List<Map<String, dynamic>> verses,
  ) async {
    final List<ContentItem> items = [];

    for (final verse in verses) {
      final item = await fetchQuranVerse(
        ayahRef: verse['ref'] as String,
        category: verse['category'] as String,
        timeCategory: verse['timeCategory'] as String,
        note: verse['note'] as String?,
      );

      if (item != null) {
        items.add(item);
      }

      // Delay to avoid rate limiting
      await Future.delayed(const Duration(milliseconds: 200));
    }

    return items;
  }

  /// Fetch wisdom quotes from quotes API
  Future<List<ContentItem>> fetchWisdomQuotes({int count = 60}) async {
    final List<ContentItem> items = [];

    try {
      final response = await _client.get(Uri.parse(quotesApi)).timeout(timeout);

      if (response.statusCode == 200) {
        final quotes = jsonDecode(response.body) as List;

        // Shuffle and take the requested count
        final shuffled = List<dynamic>.from(quotes)..shuffle(_random);
        final selected = shuffled.take(count).toList();

        for (int i = 0; i < selected.length; i++) {
          final quote = selected[i] as Map<String, dynamic>;
          final text = quote['text'] as String?;
          final author = quote['author'] as String?;

          if (text != null && text.isNotEmpty) {
            items.add(
              ContentItem(
                id: 'wisdom_$i',
                type: 'wisdom',
                category: _randomTimeCategory(),
                reference: author ?? 'Unknown',
                source: author ?? 'Unknown',
                length: _determineLength(text),
                tone: _randomTone(),
              ),
            );
          }
        }
      }
    } catch (e) {
      ErrorHandler.logError(
        '[ApiService] Error fetching wisdom quotes: $e',
        error: e,
      );
    }

    return items;
  }

  /// Determine content length based on text length
  String _determineLength(String text) {
    final wordCount = text.split(' ').length;
    if (wordCount < 15) return 'short';
    if (wordCount < 40) return 'medium';
    return 'long';
  }

  /// Get a random time category
  String _randomTimeCategory() {
    const categories = [
      'morning_motivation',
      'midday_focus',
      'afternoon_perseverance',
      'evening_gratitude',
      'night_peace',
    ];
    return categories[_random.nextInt(categories.length)];
  }

  /// Get a random tone
  String _randomTone() {
    const tones = [
      'motivational',
      'reflective',
      'encouraging',
      'peaceful',
      'focused',
    ];
    return tones[_random.nextInt(tones.length)];
  }

  /// Dispose the HTTP client
  void dispose() {
    _client.close();
  }
}
