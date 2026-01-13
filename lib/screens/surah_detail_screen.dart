import 'dart:collection';
import 'package:flutter/material.dart';

import '../data/surah_static_data.dart';
import '../models/quran_verse.dart';
import '../models/surah_info.dart';
import '../services/database_service.dart';
import '../utils/constants.dart';
import '../widgets/quran_page_text.dart';

/// SurahDetailScreen displays surah verses in flippable pages.
/// Now uses standard Madani Mushaf pagination (1-604).
/// Implements page-level caching to prevent redundant database queries.
class SurahDetailScreen extends StatefulWidget {
  final SurahInfo surah;
  final int? initialAyah;
  final int? initialPage; // Override start page (e.g. for deep linking)
  final int? highlightAyah;

  const SurahDetailScreen({
    super.key,
    required this.surah,
    this.initialAyah,
    this.initialPage,
    this.highlightAyah,
  });

  @override
  State<SurahDetailScreen> createState() => _SurahDetailScreenState();
}

class _SurahDetailScreenState extends State<SurahDetailScreen> {
  final DatabaseService _dbService = DatabaseService();
  bool _showAppBar = true;
  late final PageController _pageController;
  int _currentPage = 1; // 1-based Mushaf page
  double _fontSize = 26.0; // Default font size

  // LRU cache for loaded pages (max 100 pages to prevent memory issues)
  static const int _maxCacheSize = 100;
  final LinkedHashMap<int, List<QuranVerse>> _pageCache =
      LinkedHashMap<int, List<QuranVerse>>();
  final Set<int> _loadingPages = {};

  @override
  void initState() {
    super.initState();
    // Default to initialPage if provided, otherwise surah start page
    _currentPage = widget.initialPage ?? widget.surah.startPage;

    // Use initialAyah only if provided (logic to find exact page for ayah could be added here)
    // For now, valid startPage is sufficient for "Surah" navigation.
    // Ensure we don't start at 0.
    if (_currentPage < 1) _currentPage = 1;

    // PageController uses 0-based index, so subtract 1
    _pageController = PageController(initialPage: _currentPage - 1);

    // Preload adjacent pages
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _preloadAdjacentPages(_currentPage);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    // Clear cache on dispose to prevent memory leaks
    _pageCache.clear();
    super.dispose();
  }

  void _toggleAppBar() {
    setState(() {
      _showAppBar = !_showAppBar;
    });
  }

  void _changeFontSize(double delta) {
    setState(() {
      // Clamp font size between 16 and 40
      _fontSize = (_fontSize + delta).clamp(16.0, 40.0);
    });
  }

  /// Preload adjacent pages (next and previous)
  void _preloadAdjacentPages(int currentPage) {
    // Determine pages to preload (next 2 and previous 1 for smoother fast flipping)
    final pagesToPreload = <int>{};
    if (currentPage < 604) pagesToPreload.add(currentPage + 1);
    if (currentPage < 603) pagesToPreload.add(currentPage + 2);
    if (currentPage > 1) pagesToPreload.add(currentPage - 1);

    for (final page in pagesToPreload) {
      if (!_pageCache.containsKey(page) && !_loadingPages.contains(page)) {
        _loadingPages.add(page);
        _dbService
            .getVersesForPage(page)
            .then((verses) {
              if (mounted) {
                setState(() {
                  _loadingPages.remove(page);
                  _cachePageContent(page, verses);
                });
              }
            })
            .catchError((e) {
              if (mounted) {
                // Just remove from loading, will retry on demand if user navigates there
                setState(() {
                  _loadingPages.remove(page);
                });
              }
            });
      }
    }
  }

  /// Add page to cache with LRU eviction
  void _cachePageContent(int pageNumber, List<QuranVerse> verses) {
    // If already in cache, remove and re-add to move to end (most recently used)
    if (_pageCache.containsKey(pageNumber)) {
      _pageCache.remove(pageNumber);
    } else if (_pageCache.length >= _maxCacheSize) {
      // Remove oldest entry (first key)
      _pageCache.remove(_pageCache.keys.first);
    }
    _pageCache[pageNumber] = verses;
  }

  /// Get page from cache (returns null if not cached)
  List<QuranVerse>? _getCachedPage(int pageNumber) {
    if (_pageCache.containsKey(pageNumber)) {
      // Move to end (most recently used)
      final verses = _pageCache.remove(pageNumber)!;
      _pageCache[pageNumber] = verses;
      return verses;
    }
    return null;
  }

  String _getSurahNameForPage(int page) {
    // Find the last surah that starts on or before this page
    try {
      final surahData = surahStaticData.lastWhere(
        (data) => (data['page'] as int) <= page,
        orElse: () => surahStaticData.first,
      );
      return surahData['nameAr'] as String;
    } catch (_) {
      return widget.surah.nameAr;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFDD0), // Cream paper color
      extendBodyBehindAppBar: true,
      appBar: _showAppBar ? _buildAppBar() : null,
      body: GestureDetector(onTap: _toggleAppBar, child: _buildBody()),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppConstants.backgroundDark.withValues(alpha: 0.9),
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded),
        color: AppConstants.textPrimary,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Column(
        children: [
          Text(
            _getSurahNameForPage(_currentPage),
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppConstants.textPrimary,
            ),
          ),
          Text(
            'Page $_currentPage',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              color: AppConstants.textSecondary,
            ),
          ),
        ],
      ),
      centerTitle: true,
      actions: [
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          color: AppConstants.textSecondary,
          tooltip: 'Decrease Font Size',
          onPressed: () => _changeFontSize(-2),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          color: AppConstants.textSecondary,
          tooltip: 'Increase Font Size',
          onPressed: () => _changeFontSize(2),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            // standard Mushaf has 604 pages
            itemCount: 604,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index + 1;
              });
              // Preload next/prev pages
              _preloadAdjacentPages(_currentPage);
            },
            itemBuilder: (context, index) {
              // index 0 -> page 1
              return _buildPageContent(index + 1);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPageContent(int pageNumber) {
    // Check cache first for instant display
    final cached = _getCachedPage(pageNumber);
    if (cached != null) {
      // Cache hit - return synchronously
      return _buildPage(cached, pageNumber);
    }

    // Cache miss - load from database
    return FutureBuilder<List<QuranVerse>>(
      future: _dbService.getVersesForPage(pageNumber).then((verses) {
        // Store in cache after loading
        _cachePageContent(pageNumber, verses);
        return verses;
      }),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppConstants.primaryGreen),
          );
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final verses = snapshot.data ?? [];
        if (verses.isEmpty) {
          return const Center(child: Text('Empty Page'));
        }

        // Convert key layout info
        return _buildPage(verses, pageNumber);
      },
    );
  }

  Widget _buildPage(List<QuranVerse> verses, int pageNumber) {
    // Group verses by Surah
    final versesBySurah = <int, List<QuranVerse>>{};
    for (var v in verses) {
      if (!versesBySurah.containsKey(v.surahNumber)) {
        versesBySurah[v.surahNumber] = [];
      }
      versesBySurah[v.surahNumber]!.add(v);
    }

    return Container(
      width: double.infinity,
      height: double.infinity,
      // Cream paper color
      decoration: const BoxDecoration(color: Color(0xFFFFFDD0)),
      child: SafeArea(
        bottom: true, // Need bottom safe area for page number
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              // Constraint the width to a reasonable "page" width reference
              // This ensures text wrapping happens naturally before scaling down
              constraints: const BoxConstraints(maxWidth: 600),
              child: QuranPageText(
                pageNumber: pageNumber,
                versesBySurah: versesBySurah,
                fontSize: _fontSize,
                highlightAyah:
                    pageNumber == (widget.initialPage ?? widget.surah.startPage)
                    ? widget.highlightAyah
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
