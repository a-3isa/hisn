import 'dart:collection';
import 'package:flutter/material.dart';

import '../data/surah_static_data.dart';
import '../models/quran_verse.dart';
import '../models/surah_info.dart';
import '../services/database_service.dart';
import '../utils/constants.dart';
import '../widgets/quran_page_frame.dart';
import '../widgets/quran_page_text.dart';
import 'quran_screen.dart';
import 'bookmarks_screen.dart';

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
      bottomNavigationBar: _showAppBar ? _buildBottomBar() : null,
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
          FutureBuilder<int>(
            future: _getRubForCurrentPage(),
            builder: (context, snapshot) {
              final rub = snapshot.data;
              final pageText = 'Page $_currentPage';
              if (rub == null) {
                return Text(
                  pageText,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppConstants.textSecondary,
                  ),
                );
              }

              // 1 Rub = 1/4 Hizb
              // Hizb = ceil(rub / 4)
              // Juz = ceil(rub / 8)
              // Quarter in Hizb = (rub - 1) % 4 + 1

              final hizb = ((rub - 1) ~/ 4) + 1;
              final juz = ((rub - 1) ~/ 8) + 1;
              final quarter = ((rub - 1) % 4) + 1;

              // Compact format: Juz 1 • Hizb 1 • 1/4
              return Text(
                '$pageText • Juz $juz • Hizb $hizb • $quarter/4',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10, // Slightly smaller to fit
                  color: AppConstants.textSecondary,
                ),
              );
            },
          ),
        ],
      ),
      centerTitle: true,
      actions: [
        // Actions moved to bottom bar
        const SizedBox(width: 8),
      ],
    );
  }

  Future<int> _getRubForCurrentPage() async {
    // Get first verse of current page to determine Rub
    final verses = await _dbService.getVersesForPage(_currentPage);
    if (verses.isNotEmpty) {
      final v = verses.first;
      return _dbService.getRubForAyah(v.surahNumber, v.ayaNumber);
    }
    return 1;
  }

  Widget _buildBottomBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppConstants.backgroundDark.withValues(alpha: 0.95),
        border: Border(top: BorderSide(color: AppConstants.divider)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildBottomAction(
              icon: Icons.list_rounded,
              label: 'Surah',
              onTap: _navigateToSurahList,
            ),
            _buildBottomAction(
              icon: Icons.format_list_numbered_rtl_rounded,
              label: 'Page',
              onTap: _showPagePicker,
            ),
            _buildBottomAction(
              icon: Icons.pie_chart_rounded, // Best approx for Juz/Hezb
              label: 'Juz',
              onTap: _showJuzPicker,
            ),
            _buildBottomAction(
              icon: Icons.bookmark_border_rounded,
              label: 'Saved',
              onTap: _navigateToBookmarks,
            ),
            _buildBottomAction(
              icon: Icons.format_size_rounded,
              label: 'Font',
              onTap: _showFontSettings,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppConstants.textSecondary, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10,
                color: AppConstants.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToSurahList() {
    // If we can pop to QuranScreen, do that.
    // Otherwise push it.
    // Simple check: Navigator.of(context).canPop() might be true for Home too.
    // Let's just push replacement or push.
    // If present in stack, we might want to pop until.
    // For simplicity, just push QuranScreen. User can navigate back.
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const QuranScreen()));
  }

  void _navigateToBookmarks() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const BookmarksScreen()));
  }

  void _showPagePicker() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppConstants.backgroundDark,
        title: Text(
          'Go to Page',
          style: TextStyle(color: AppConstants.textPrimary),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          style: TextStyle(color: AppConstants.textPrimary),
          decoration: InputDecoration(
            hintText: '1 - 604',
            hintStyle: TextStyle(color: AppConstants.textSecondary),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: AppConstants.textSecondary),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: AppConstants.primaryGreen),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final page = int.tryParse(controller.text);
              if (page != null && page >= 1 && page <= 604) {
                Navigator.pop(context);
                _jumpToPage(page);
              }
            },
            child: Text(
              'Go',
              style: TextStyle(color: AppConstants.primaryGreen),
            ),
          ),
        ],
      ),
    );
  }

  void _showJuzPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor:
          Colors.transparent, // Transparent to let sheet handle styling
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: DraggableScrollableSheet(
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          minChildSize: 0.5,
          builder: (context, scrollController) => GestureDetector(
            onTap: () {}, // Prevent closing when tapping the content
            child: Container(
              decoration: BoxDecoration(
                color: AppConstants.backgroundDark,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: AppConstants.textSecondary.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      'Select Juz / Hezb',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: DatabaseService().getHizbQuarters(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: AppConstants.primaryGreen,
                            ),
                          );
                        }

                        final quarters = snapshot.data ?? [];
                        // quarters list now contains {'rub', 'surah', 'ayah', ...}
                        // and possibly 'page' from DB fallback or lookup.
                        // But JSON only has rub, surah, ayah. Page is not in JSON.
                        // We need to resolve pages for these quarters if we want to navigate.

                        // Actually, the previous implementation depended on 'page' being present.
                        // If we use JSON, we might miss 'page'.
                        // However, we can use DatabaseService to resolve page on demand or just navigate to (surah, ayah) if we had a method for that.
                        // DatabaseService has getPageForAyah(surah, ayah).

                        // For the list view, strictly speaking, we need the page to show "Page X".
                        // Ideally we should enhance getHizbQuarters to also fetch page numbers if missing.
                        // But let's handle it here: if page is missing, we can fetch it or just show Surah/Ayah.

                        return ListView.builder(
                          controller: scrollController,
                          itemCount: 30,
                          itemBuilder: (context, index) {
                            final juz = index + 1;

                            // Calculate Juz start based on the 1st quarter of this Juz
                            // Juz J starts at Rub (J-1)*8 + 1
                            // q index = (J-1)*8
                            final juzStartIndex = (juz - 1) * 8;
                            int juzStartPage = 1;

                            if (juzStartIndex < quarters.length) {
                              final q = quarters[juzStartIndex];
                              if (q['page'] != null) {
                                juzStartPage = q['page'];
                              } else {
                                // Estimate or fetch?
                                // We'll trust static data for fallback for now to avoid async chaos in build
                                juzStartPage =
                                    AppConstants.juzStartPages[juz] ?? 1;
                              }
                            } else {
                              juzStartPage =
                                  AppConstants.juzStartPages[juz] ?? 1;
                            }

                            return Theme(
                              data: Theme.of(
                                context,
                              ).copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                title: Text(
                                  'Juz $juz',
                                  style: TextStyle(
                                    color: AppConstants.textPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  'Page $juzStartPage',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppConstants.textSecondary,
                                  ),
                                ),
                                iconColor: AppConstants.primaryGreen,
                                collapsedIconColor: AppConstants.textSecondary,
                                children: [
                                  _buildHezbTile(juz, 1, quarters),
                                  _buildHezbTile(juz, 2, quarters),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHezbTile(
    int juz,
    int hezbLocal,
    List<Map<String, dynamic>> allQuarters,
  ) {
    // Global Hezb Number (1-60)
    final hezbGlobal = (juz - 1) * 2 + hezbLocal;

    // Index of the first quarter of this Hezb
    final hezbStartIndex = (hezbGlobal - 1) * 4;

    int hezbStartPage = 1;
    if (hezbStartIndex < allQuarters.length) {
      final q = allQuarters[hezbStartIndex];
      if (q['page'] != null) {
        hezbStartPage = q['page'];
      } else {
        // Fallback: This will happen if using JSON without page data
        // We really should look up the page. But for UI rendering:
        hezbStartPage =
            (AppConstants.juzStartPages[juz] ?? 1) + ((hezbLocal - 1) * 10);
      }
    }

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        title: Text(
          'Hezb $hezbGlobal',
          style: TextStyle(
            color: AppConstants.textPrimary.withValues(alpha: 0.9),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Page $hezbStartPage',
          style: TextStyle(
            fontSize: 11,
            color: AppConstants.textSecondary.withValues(alpha: 0.7),
          ),
        ),
        iconColor: AppConstants.secondaryGold,
        collapsedIconColor: AppConstants.textSecondary.withValues(alpha: 0.5),
        childrenPadding: const EdgeInsets.only(left: 16, bottom: 8),
        children: List.generate(4, (i) {
          final quarterNum = i + 1;

          // Absolute index in the quarters list
          final globalQuarterIndex = hezbStartIndex + i;

          int page = hezbStartPage;
          String details = '';

          if (globalQuarterIndex < allQuarters.length) {
            final q = allQuarters[globalQuarterIndex];
            // If page is available, use it. Otherwise approximate or ideally fetch.
            if (q['page'] != null) {
              page = q['page'];
            } else {
              // Roughly 2.5 pages per quarter
              page = hezbStartPage + (i * 2);
            }
            details = 'Surah ${q['surah']} : Ayah ${q['ayah']}';
          } else {
            // Fallback
            page = hezbStartPage + (i * 2);
          }

          return ListTile(
            dense: true,
            title: Text(
              'Quarter $quarterNum',
              style: TextStyle(color: AppConstants.textSecondary),
            ),
            subtitle: details.isNotEmpty
                ? Text(
                    details,
                    style: TextStyle(
                      color: AppConstants.textSecondary.withValues(alpha: 0.5),
                      fontSize: 10,
                    ),
                  )
                : null,
            trailing: Text(
              'Page $page',
              style: TextStyle(
                color: AppConstants.primaryGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
            onTap: () async {
              // If page is missing (from JSON), we must find it to jump
              Navigator.pop(context);

              if (globalQuarterIndex < allQuarters.length) {
                final q = allQuarters[globalQuarterIndex];
                if (q['page'] != null) {
                  _jumpToPage(q['page']);
                } else {
                  // Fetch page dynamically if missing
                  final p = await _dbService.getPageForAyah(
                    q['surah'],
                    q['ayah'],
                  );
                  _jumpToPage(p);
                }
              } else {
                _jumpToPage(page);
              }
            },
          );
        }),
      ),
    );
  }

  void _showFontSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppConstants.backgroundDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Font Size',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textPrimary,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Icon(
                      Icons.format_size,
                      size: 20,
                      color: AppConstants.textSecondary,
                    ),
                    Expanded(
                      child: Slider(
                        value: _fontSize,
                        min: 16.0,
                        max: 40.0,
                        divisions: 12,
                        activeColor: AppConstants.primaryGreen,
                        label: _fontSize.round().toString(),
                        onChanged: (value) {
                          setModalState(() {}); // Update slider locally
                          _changeFontSize(value - _fontSize); // Update parent
                        },
                      ),
                    ),
                    Icon(
                      Icons.format_size,
                      size: 32,
                      color: AppConstants.textPrimary,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: _fontSize,
                      color: AppConstants.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _jumpToPage(int page) {
    if (page < 1) page = 1;
    if (page > 604) page = 604;

    // Calculate page index (0-based)
    final index = page - 1;

    // Use jumpToPage for instant, or animateToPage
    _pageController.jumpToPage(index);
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

    return QuranPageFrame(
      child: SafeArea(
        bottom: true,
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Container(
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
