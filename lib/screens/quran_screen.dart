// lib/screens/quran_screen.dart
// Screen for browsing Quran surahs, pages, and juz/hizb/rub' divisions

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hisn/screens/surah_screen_new.dart';
import 'package:quran_library/quran.dart';
import '../utils/error_handler.dart';

import '../models/surah_info.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import '../data/surah_static_data.dart';
import '../data/quran_divisions_data.dart';
import '../l10n/generated/app_localizations.dart';

// ---------------------------------------------------------------------------
// Top-level helpers (shared by all three tab bodies)
// ---------------------------------------------------------------------------

Route<void> _buildInstantRoute(Widget screen) {
  return PageRouteBuilder<void>(
    pageBuilder: (context, animation, secondaryAnimation) => screen,
    maintainState: false,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
  );
}

String _rubLabelAt(int localIndex, bool isArabic) {
  const arLabels = ['الربع الأول', 'النصف', 'الربع الثالث', 'الربع الأخير'];
  const enLabels = ['First Quarter', 'Half', 'Third Quarter', 'Last Quarter'];
  return isArabic ? arLabels[localIndex % 4] : enLabels[localIndex % 4];
}

class _PageEntry {
  final int pageNumber;
  const _PageEntry({required this.pageNumber});
}

List<_PageEntry> _buildPageEntries() {
  return List.generate(604, (index) => _PageEntry(pageNumber: index + 1));
}

// ---------------------------------------------------------------------------
// QuranScreen
// ---------------------------------------------------------------------------

/// QuranScreen displays Quran navigation in three tabs: Surah, Page, and Juz.
class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen>
    with SingleTickerProviderStateMixin {
  List<SurahInfo> _surahs = [];
  bool _isLoading = true;
  bool _isFetching = false;
  String? _error;

  late TabController _tabController;
  final ScrollController _surahScrollController = ScrollController();
  final ScrollController _pageScrollController = ScrollController();
  final ScrollController _juzScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadSurahs();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _surahScrollController.dispose();
    _pageScrollController.dispose();
    _juzScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadSurahs() async {
    if (_isFetching) return;
    _isFetching = true;
    if (mounted && _surahs.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final surahs = surahStaticData.map((data) {
        return SurahInfo(
          id: data['id'] as int,
          nameAr: data['nameAr'] as String,
          nameEn: data['nameEn'] as String,
          verseCount: data['verses'] as int,
          type: data['type'] as String,
          startPage: data['page'] as int,
        );
      }).toList();
      if (mounted) {
        setState(() {
          _surahs = surahs;
          _isLoading = false;
          _error = null;
        });
      }
      debugPrint(
        '[${DateTime.now()}] [QuranScreen] Surahs loaded successfully from static data',
      );
    } catch (e) {
      ErrorHandler.logError(
        '[${DateTime.now()}] [QuranScreen] Error loading surahs: $e',
        error: e,
      );
      _handleError(e.toString(), e);
    } finally {
      _isFetching = false;
    }
  }

  void _handleError(String message, Object error) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _isLoading = false;
    });
  }

  void _retrySurahs() {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    _loadSurahs();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final isArabic = LocaleHelper.isArabic;
    return AppBar(
      backgroundColor: theme.appBarTheme.backgroundColor,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded),
        color: theme.textTheme.bodyLarge?.color,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(
        isArabic ? 'القرآن الكريم' : 'QURAN',
        style: TextStyle(
          fontFamily: isArabic ? 'Amiri' : 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: isArabic ? 0 : 2,
          color: theme.textTheme.bodyLarge?.color,
        ),
      ),
      bottom: TabBar(
        controller: _tabController,
        isScrollable: false,
        indicatorColor: AppConstants.primaryGreen,
        indicator: BoxDecoration(
          color: AppConstants.primaryGreen,
          borderRadius: BorderRadius.circular(8),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: const EdgeInsets.symmetric(
          horizontal: 4,
          vertical: 4,
        ),
        labelColor: Colors.white,
        unselectedLabelColor: theme.textTheme.bodySmall?.color,
        labelStyle: TextStyle(
          fontFamily: isArabic ? 'Amiri' : 'Inter',
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: isArabic ? 'Amiri' : 'Inter',
          fontSize: 13,
        ),
        tabs: [
          Tab(text: l10n?.quranTabSurahs ?? (isArabic ? 'السور' : 'Surahs')),
          Tab(text: l10n?.quranTabPages ?? (isArabic ? 'الصفحات' : 'Pages')),
          Tab(text: l10n?.quranTabJuz ?? (isArabic ? 'الأجزاء' : 'Juz')),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return TabBarView(
      controller: _tabController,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _SurahTabBody(
          surahs: _surahs,
          isLoading: _isLoading,
          error: _error,
          scrollController: _surahScrollController,
          onRetry: _retrySurahs,
        ),
        _PageTabBody(scrollController: _pageScrollController),
        _JuzTabBody(scrollController: _juzScrollController),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Tab 0: Surah
// ---------------------------------------------------------------------------

class _SurahTabBody extends StatefulWidget {
  final List<SurahInfo> surahs;
  final bool isLoading;
  final String? error;
  final ScrollController scrollController;
  final VoidCallback onRetry;

  const _SurahTabBody({
    required this.surahs,
    required this.isLoading,
    required this.error,
    required this.scrollController,
    required this.onRetry,
  });

  @override
  State<_SurahTabBody> createState() => _SurahTabBodyState();
}

class _SurahTabBodyState extends State<_SurahTabBody>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppConstants.primaryGreen),
      );
    }
    if (widget.error != null) {
      return _buildErrorBody();
    }
    return _buildSurahList();
  }

  Widget _buildErrorBody() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 48,
            color: AppConstants.error,
          ),
          const SizedBox(height: 16),
          Text(
            LocaleHelper.isArabic
                ? 'خطأ في تحميل السور'
                : 'Error loading surahs',
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 16,
              color: Theme.of(
                context,
              ).textTheme.bodyLarge?.color?.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: widget.onRetry,
            child: Text(LocaleHelper.isArabic ? 'إعادة المحاولة' : 'Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildSurahList() {
    return RefreshIndicator(
      onRefresh: () async => widget.onRetry(),
      color: AppConstants.primaryGreen,
      child: ListView.builder(
        controller: widget.scrollController,
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: widget.surahs.length,
        itemBuilder: (context, index) => _buildSurahCard(widget.surahs[index]),
      ),
    );
  }

  Widget _buildSurahCard(SurahInfo surah) {
    return GestureDetector(
      onTap: () => _navigateToSurah(surah),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppConstants.primaryGreen.withValues(alpha: 0.1),
              AppConstants.backgroundMid.withValues(alpha: 0.2),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppConstants.primaryGreen.withValues(alpha: 0.15),
          ),
        ),
        child: Row(
          children: [
            // Surah number
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppConstants.primaryGreen.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  '${surah.id}',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.primaryGreen,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Surah names
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    surah.nameAr,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    surah.nameEn,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                ],
              ),
            ),
            // Verse count and type
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: surah.type == 'meccan'
                        ? AppConstants.secondaryGold.withValues(alpha: 0.2)
                        : AppConstants.primaryGreen.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    surah.type == 'meccan'
                        ? (LocaleHelper.isArabic ? 'مكية' : 'Meccan')
                        : (LocaleHelper.isArabic ? 'مدنية' : 'Medinan'),
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: surah.type == 'meccan'
                          ? AppConstants.secondaryGold
                          : AppConstants.primaryGreen,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  LocaleHelper.isArabic
                      ? '${surah.verseCount} آية'
                      : '${surah.verseCount} verses',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 11,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToSurah(SurahInfo surah) {
    HapticFeedback.lightImpact();
    Navigator.of(
      context,
    ).push(_buildInstantRoute(SurahScreen(surahNumber: surah.id)));
  }
}

// ---------------------------------------------------------------------------
// Tab 1: Page
// ---------------------------------------------------------------------------

class _PageTabBody extends StatefulWidget {
  final ScrollController scrollController;
  const _PageTabBody({required this.scrollController});

  @override
  State<_PageTabBody> createState() => _PageTabBodyState();
}

class _PageTabBodyState extends State<_PageTabBody>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final List<_PageEntry> _entries;

  @override
  void initState() {
    super.initState();
    _entries = _buildPageEntries();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // final isArabic = LocaleHelper.isArabic;
    return GridView.builder(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 8,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1,
      ),
      itemCount: _entries.length,
      itemBuilder: (context, index) {
        final entry = _entries[index];
        return GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.of(context).push(
              _buildInstantRoute(SurahScreen(pageNumber: entry.pageNumber)),
            );
          },
          child: Container(
            decoration: BoxDecoration(
              color: AppConstants.primaryGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppConstants.primaryGreen.withValues(alpha: 0.1),
              ),
            ),
            child: Center(
              child: Text(
                '${entry.pageNumber}',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.primaryGreen,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Tab 2: Juz / Hizb / Rub'
// ---------------------------------------------------------------------------

class _JuzTabBody extends StatefulWidget {
  final ScrollController scrollController;
  const _JuzTabBody({required this.scrollController});

  @override
  State<_JuzTabBody> createState() => _JuzTabBodyState();
}

class _JuzTabBodyState extends State<_JuzTabBody>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final accentColor = AppConstants.primaryGreen;
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final l10n = AppLocalizations.of(context);
    final isArabic = LocaleHelper.isArabic;

    final juzNames = QuranLibrary.allJoz;
    final hizbNames = QuranLibrary.allHizb;

    return ListView.builder(
      controller: widget.scrollController,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      itemCount: 30,
      itemBuilder: (context, juzIndex) {
        final juz = juzStaticData[juzIndex];
        final juzNumber = juz['juz']!;
        final juzName = isArabic
            ? juzNames[juzIndex]
            : (l10n?.quranJuzLabel(juzNumber) ?? 'Juz $juzNumber');

        final hizb1Index = juzIndex * 2;
        final hizb2Index = juzIndex * 2 + 1;

        return Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            decoration: BoxDecoration(
              border: Border.all(color: accentColor.withValues(alpha: 0.15)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ExpansionTile(
              initiallyExpanded: false,
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              leading: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    '$juzNumber',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.primaryGreen,
                    ),
                  ),
                ),
              ),
              title: Text(
                juzName,
                style: TextStyle(
                  fontFamily: isArabic ? 'Amiri' : 'Inter',
                  fontSize: isArabic ? 18 : 15,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
              iconColor: accentColor,
              collapsedIconColor: textColor.withValues(alpha: 0.5),
              children: [
                _buildHizbTile(
                  context,
                  hizb1Index,
                  hizbNames,
                  isArabic,
                  l10n,
                  accentColor,
                  textColor,
                ),
                _buildHizbTile(
                  context,
                  hizb2Index,
                  hizbNames,
                  isArabic,
                  l10n,
                  accentColor,
                  textColor,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHizbTile(
    BuildContext context,
    int hizbIndex,
    List<String> hizbNames,
    bool isArabic,
    AppLocalizations? l10n,
    Color accentColor,
    Color textColor,
  ) {
    final hizb = hizbStaticData[hizbIndex];
    final hizbNumber = hizb['hizb']!;
    final hizbName = isArabic
        ? hizbNames[hizbIndex]
        : (l10n?.quranHizbLabel(hizbNumber) ?? 'Hizb $hizbNumber');

    final rubStartIndex = hizbIndex * 4;

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          title: Text(
            hizbName,
            style: TextStyle(
              fontFamily: isArabic ? 'Amiri' : 'Inter',
              fontSize: isArabic ? 16 : 13,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
          iconColor: accentColor,
          collapsedIconColor: textColor.withValues(alpha: 0.4),
          children: List.generate(4, (localIndex) {
            final rub = rubStaticData[rubStartIndex + localIndex];
            final rubStartPage = rub['startPage']!;
            final rubLabel = _rubLabelAt(localIndex, isArabic);
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 0,
              ),
              minVerticalPadding: 4,
              title: Text(
                rubLabel,
                style: TextStyle(
                  fontFamily: isArabic ? 'Amiri' : 'Inter',
                  fontSize: isArabic ? 15 : 13,
                  color: textColor.withValues(alpha: 0.85),
                ),
              ),
              trailing: Text(
                isArabic ? 'ص $rubStartPage' : 'p.$rubStartPage',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: accentColor.withValues(alpha: 0.8),
                ),
              ),
              onTap: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).push(
                  _buildInstantRoute(SurahScreen(pageNumber: rubStartPage)),
                );
              },
            );
          }),
        ),
      ),
    );
  }
}
