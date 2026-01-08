// lib/services/content_initializer.dart
// Content initialization service for loading and managing content library

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/content_item.dart';
import 'storage_service.dart';
import 'api_service.dart';

/// ContentInitializer handles loading content from JSON files and APIs.
class ContentInitializer {
  final ApiService _apiService = ApiService();

  /// **Fast Start**: Load content locally (Storage -> Bundled).
  /// Returns immediately so the app allows interaction.
  Future<List<ContentItem>> loadLocalContent() async {
    if (kDebugMode)
      print('[ContentInitializer] 🚀 Starting local content load...');
    List<ContentItem> allContent = [];

    // Step 1: Try loading from Hive Storage (cached API content)
    try {
      allContent = StorageService.loadContentItems();
      if (allContent.isNotEmpty) {
        if (kDebugMode) {
          print(
            '[ContentInitializer] ✅ Loaded ${allContent.length} items from local storage',
          );
        }
        return allContent;
      }
    } catch (e) {
      if (kDebugMode) print('[ContentInitializer] ⚠️ Storage load failed: $e');
    }

    // Step 2: Fall back to Bundled JSON if storage is empty
    if (allContent.isEmpty) {
      if (kDebugMode) {
        print(
          '[ContentInitializer] 📦 Storage empty, loading bundled content...',
        );
      }
      allContent = await initializeFromBundledContent();

      // Save bundled content to storage so it's ready next time
      if (allContent.isNotEmpty) {
        await StorageService.saveContentItems(allContent);
      }
    }

    return allContent;
  }

  /// **Background Update**: Fetch fresh content from API.
  /// Call this without awaiting it to avoid blocking UI.
  Future<void> syncWithApi() async {
    if (kDebugMode)
      print('[ContentInitializer] 🔄 Starting background API sync...');
    try {
      final freshContent = await fetchFromApis();

      if (freshContent.isNotEmpty) {
        if (kDebugMode) {
          print(
            '[ContentInitializer] ☁️ Fetched ${freshContent.length} fresh items from API',
          );
        }

        // Save to storage for NEXT launch (or immediate reload if supported)
        await StorageService.saveContentItems(freshContent);
        await StorageService.saveLastUpdateDate(DateTime.now());
        if (kDebugMode)
          print('[ContentInitializer] ✅ Content updated in background');
      } else {
        if (kDebugMode)
          print('[ContentInitializer] ⚠️ API returned empty content');
      }
    } catch (e) {
      if (kDebugMode)
        print('[ContentInitializer] ❌ Background sync failed: $e');
      // No big deal, we have local content
    }
  }

  /// Deprecated: specific use only. Use [loadLocalContent] + [syncWithApi] instead.
  Future<List<ContentItem>> initializeContent() async {
    // Legacy support: just do local load + wait for sync (old behavior)
    final local = await loadLocalContent();
    if (local.isEmpty) {
      await syncWithApi();
      return StorageService.loadContentItems();
    }
    // Fire and forget sync if we have local data
    syncWithApi();
    return local;
  }

  /// Initialize content library from local JSON files.
  /// This is the primary method - loads pre-bundled content without network.
  Future<List<ContentItem>> initializeFromBundledContent() async {
    if (kDebugMode) print('[ContentInitializer] Loading bundled content...');
    final List<ContentItem> allContent = [];

    try {
      // Load Quran verses from bundled JSON
      final quranContent = await _loadQuranFromJson();
      allContent.addAll(quranContent);
      if (kDebugMode)
        print(
          '[ContentInitializer] Loaded ${quranContent.length} Quran verses',
        );

      // Load Hadiths from bundled JSON
      final hadithContent = await _loadHadithsFromJson();
      allContent.addAll(hadithContent);
      if (kDebugMode)
        print('[ContentInitializer] Loaded ${hadithContent.length} Hadiths');

      // Load Wisdom from bundled JSON
      final wisdomContent = await _loadWisdomFromJson();
      allContent.addAll(wisdomContent);
      if (kDebugMode)
        print(
          '[ContentInitializer] Loaded ${wisdomContent.length} Wisdom quotes',
        );

      // Load Supplications from bundled JSON
      final supplicationContent = await _loadSupplicationsFromJson();
      allContent.addAll(supplicationContent);
      if (kDebugMode)
        print(
          '[ContentInitializer] Loaded ${supplicationContent.length} Supplications',
        );

      // Save to storage
      await StorageService.saveContentItems(allContent);
      await StorageService.saveLastUpdateDate(DateTime.now());

      if (kDebugMode) {
        print(
          '[ContentInitializer] Saved ${allContent.length} total items to storage',
        );
      }
    } catch (e) {
      if (kDebugMode)
        print('[ContentInitializer] Error loading bundled content: $e');
    }

    return allContent;
  }

  /// Load Quran verses from bundled quran.json file.
  /// The file contains an array of surahs, each with a "verses" array.
  Future<List<ContentItem>> _loadQuranFromJson() async {
    try {
      final jsonString = await rootBundle.loadString(
        'assets/content/quran.json',
      );
      final List<dynamic> surahs = jsonDecode(jsonString);

      final List<ContentItem> items = [];

      for (final surah in surahs) {
        final surahData = surah as Map<String, dynamic>;
        final surahId = surahData['id'] as int;
        final surahName = surahData['name'] as String;
        final transliteration = surahData['transliteration'] as String?;
        final verses = surahData['verses'] as List<dynamic>?;

        if (verses == null || verses.isEmpty) continue;

        // Create a ContentItem for each verse in this surah
        for (final verse in verses) {
          final verseData = verse as Map<String, dynamic>;
          final verseId = verseData['id'] as int;
          final verseText = verseData['text'] as String;

          // Get English translation if available (from our curated translations)
          final ref = '$surahId:$verseId';
          final translation = _getQuranTranslation(ref);

          items.add(
            ContentItem(
              id: 'quran_${surahId}_$verseId',
              type: 'quran',
              category: 'general',
              arabic: verseText,
              transliteration: transliteration,
              english: translation ?? 'Surah $surahName, Verse $verseId',
              reference: '$surahName $surahId:$verseId',
              source: 'القرآن الكريم (Noble Quran)',
              length: _determineLength(verseText),
              tone: 'peaceful',
            ),
          );
        }
      }

      return items;
    } catch (e) {
      if (kDebugMode)
        print('[ContentInitializer] Error loading Quran JSON: $e');
      return [];
    }
  }

  /// Load Hadiths from bundled JSON file.
  Future<List<ContentItem>> _loadHadithsFromJson() async {
    try {
      final jsonString = await rootBundle.loadString(
        'assets/content/hadiths.json',
      );
      final List<dynamic> hadiths = jsonDecode(jsonString);

      return hadiths.map((hadith) {
        final h = hadith as Map<String, dynamic>;
        return ContentItem(
          id: h['id'] as String,
          type: 'hadith',
          category: h['category'] as String,
          arabic: h['arabic'] as String?,
          english: h['english'] as String,
          reference: h['reference'] as String,
          source: h['source'] as String,
          length: _determineLength(h['english'] as String),
          tone: h['tone'] as String,
        );
      }).toList();
    } catch (e) {
      if (kDebugMode)
        print('[ContentInitializer] Error loading Hadiths JSON: $e');
      return [];
    }
  }

  /// Load Wisdom quotes from bundled JSON file.
  Future<List<ContentItem>> _loadWisdomFromJson() async {
    try {
      final jsonString = await rootBundle.loadString(
        'assets/content/wisdom.json',
      );
      final List<dynamic> wisdom = jsonDecode(jsonString);

      return wisdom.map((quote) {
        final w = quote as Map<String, dynamic>;
        return ContentItem(
          id: w['id'] as String,
          type: 'wisdom',
          category: w['category'] as String,
          arabic: w['arabic'] as String?,
          english: w['english'] as String,
          reference: w['reference'] as String,
          source: w['source'] as String?,
          length: _determineLength(w['english'] as String),
          tone: w['tone'] as String,
        );
      }).toList();
    } catch (e) {
      if (kDebugMode)
        print('[ContentInitializer] Error loading Wisdom JSON: $e');
      return [];
    }
  }

  /// Load Supplications from bundled hisnulmuslim.json file.
  /// The file is structured as a dictionary with Arabic category titles as keys.
  Future<List<ContentItem>> _loadSupplicationsFromJson() async {
    try {
      final jsonString = await rootBundle.loadString(
        'assets/content/hisnulmuslim.json',
      );
      // hisnulmuslim.json is a dictionary: { "أذكار الاستيقاظ": { "text": [...] }, ... }
      final Map<String, dynamic> categories = jsonDecode(jsonString);

      final List<ContentItem> items = [];
      int index = 0;

      for (final entry in categories.entries) {
        final categoryTitle = entry.key; // Arabic category name
        final categoryData = entry.value as Map<String, dynamic>;
        final texts = categoryData['text'] as List<dynamic>?;

        if (texts == null || texts.isEmpty) continue;

        // Create a ContentItem for each text entry in this category
        for (int i = 0; i < texts.length; i++) {
          final arabicText = texts[i] as String;

          items.add(
            ContentItem(
              id: 'supplication_${index}_$i',
              type: 'supplication',
              category: categoryTitle,
              arabic: arabicText,
              english: categoryTitle, // Use category as English reference
              reference: 'حصن المسلم - $categoryTitle',
              source: 'حصن المسلم (Hisnul Muslim)',
              length: _determineLength(arabicText),
              tone: 'reflective',
            ),
          );
        }
        index++;
      }

      return items;
    } catch (e) {
      if (kDebugMode)
        print('[ContentInitializer] Error loading Supplications JSON: $e');
      return [];
    }
  }

  /// Fetch content from APIs (requires network).
  /// Use this for updating or refreshing content.
  Future<List<ContentItem>> fetchFromApis() async {
    if (kDebugMode) print('[ContentInitializer] Fetching content from APIs...');
    final List<ContentItem> allContent = [];

    try {
      // Load verse references
      final jsonString = await rootBundle.loadString(
        'assets/content/quran_verses.json',
      );
      final List<dynamic> verseRefs = jsonDecode(jsonString);

      // Fetch from Quran API
      if (kDebugMode)
        print('[ContentInitializer] Fetching Quran verses from API...');
      final quranVerses = await _apiService.fetchQuranVerses(
        verseRefs.cast<Map<String, dynamic>>(),
      );
      allContent.addAll(quranVerses);
      if (kDebugMode)
        print(
          '[ContentInitializer] Fetched ${quranVerses.length} Quran verses',
        );

      // Fetch wisdom quotes from API
      if (kDebugMode)
        print('[ContentInitializer] Fetching wisdom quotes from API...');
      final wisdom = await _apiService.fetchWisdomQuotes(count: 30);
      allContent.addAll(wisdom);
      if (kDebugMode)
        print('[ContentInitializer] Fetched ${wisdom.length} wisdom quotes');

      // Also load bundled hadiths (API not used for hadiths)
      final hadiths = await _loadHadithsFromJson();
      allContent.addAll(hadiths);
    } catch (e) {
      if (kDebugMode)
        print('[ContentInitializer] Error fetching from APIs: $e');
    }

    return allContent;
  }

  /// Check if content needs updating (weekly check).
  bool needsContentUpdate() {
    final lastUpdate = StorageService.getLastUpdateDate();
    if (lastUpdate == null) return true;

    final daysSinceUpdate = DateTime.now().difference(lastUpdate).inDays;
    return daysSinceUpdate > 7;
  }

  /// Update content if needed.
  Future<void> updateContentIfNeeded() async {
    if (needsContentUpdate()) {
      if (kDebugMode)
        print('[ContentInitializer] Content is outdated. Updating...');
      await initializeFromBundledContent();
    } else {
      if (kDebugMode) print('[ContentInitializer] Content is up to date');
    }
  }

  /// Determine content length based on text.
  String _determineLength(String text) {
    final wordCount = text.split(' ').length;
    if (wordCount < 15) return 'short';
    if (wordCount < 40) return 'medium';
    return 'long';
  }

  /// Get pre-translated Quran verses (curated translations).
  String? _getQuranTranslation(String ref) {
    // Map of curated translations for key verses
    const translations = {
      '94:5': 'For indeed, with hardship comes ease.',
      '94:6': 'Indeed, with hardship comes ease.',
      '2:255':
          'Allah - there is no deity except Him, the Ever-Living, the Sustainer of existence.',
      '103:1': 'By time,',
      '103:2': 'Indeed, mankind is in loss,',
      '103:3':
          'Except for those who have believed and done righteous deeds and advised each other to truth and advised each other to patience.',
      '2:153':
          'O you who have believed, seek help through patience and prayer. Indeed, Allah is with the patient.',
      '2:152':
          'So remember Me; I will remember you. And be grateful to Me and do not deny Me.',
      '13:28':
          'Those who have believed and whose hearts are assured by the remembrance of Allah. Unquestionably, by the remembrance of Allah hearts are assured.',
      '39:53':
          'Say, O My servants who have transgressed against themselves, do not despair of the mercy of Allah. Indeed, Allah forgives all sins.',
      '2:216':
          'Perhaps you hate a thing and it is good for you; and perhaps you love a thing and it is bad for you. And Allah Knows, while you know not.',
      '14:7':
          'If you are grateful, I will surely increase you; but if you deny, indeed, My punishment is severe.',
      '93:7': 'And He found you lost and guided you.',
      '65:3': 'And whoever relies upon Allah - then He is sufficient for him.',
      '3:139':
          'So do not weaken and do not grieve, and you will be superior if you are believers.',
      '2:286':
          'Allah does not charge a soul except with that within its capacity.',
      '29:69':
          'And those who strive for Us - We will surely guide them to Our ways.',
      '93:1': 'By the morning brightness.',
      '93:3': 'Your Lord has not taken leave of you, nor has He detested you.',
      '93:4': 'And the Hereafter is better for you than the first life.',
      '93:5': 'And your Lord is going to give you, and you will be satisfied.',
      '3:173':
          'Sufficient for us is Allah, and He is the best Disposer of affairs.',
      '40:60': 'And your Lord says, Call upon Me; I will respond to you.',
      '2:45':
          'And seek help through patience and prayer, and indeed, it is difficult except for the humbly submissive.',
      '2:155':
          'And We will surely test you with something of fear and hunger and a loss of wealth and lives and fruits.',
      '2:156':
          'Who, when disaster strikes them, say, Indeed we belong to Allah, and indeed to Him we will return.',
      '2:157':
          'Those are the ones upon whom are blessings from their Lord and mercy.',
      '2:186':
          'And when My servants ask you concerning Me - indeed I am near. I respond to the invocation of the supplicant when he calls upon Me.',
      '67:2':
          'He who created death and life to test you as to which of you is best in deed.',
      '112:1': 'Say, He is Allah, the One.',
      '112:2': 'Allah, the Eternal Refuge.',
      '1:2': 'All praise is due to Allah, Lord of the worlds.',
      '1:5': 'It is You we worship and You we ask for help.',
      '1:6': 'Guide us to the straight path.',
      '20:114': 'My Lord, increase me in knowledge.',
      '49:13':
          'Indeed, the most noble of you in the sight of Allah is the most righteous of you.',
    };

    return translations[ref];
  }

  /// Dispose resources.
  void dispose() {
    _apiService.dispose();
  }
}
