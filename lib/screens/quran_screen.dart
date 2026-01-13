// lib/screens/quran_screen.dart
// Screen for browsing Quran surahs and pages

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/surah_info.dart';
import '../services/database_service.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import 'surah_detail_screen.dart';
import 'bookmarks_screen.dart';

/// QuranScreen displays all 114 surahs in a beautiful list layout.
class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  List<SurahInfo> _surahs = [];
  List<SurahInfo> _filteredSurahs = [];
  bool _isLoading = true;
  String? _error;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSurahs();
    // Auto-navigate to last read position or Page 1 on first load
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkLastRead());
  }

  void _checkLastRead() {
    final lastRead = StorageService.loadLastReadPosition();
    if (lastRead != null) {
      // Navigate to saved position
      // We need to find the SurahInfo for this page to navigate correctly
      // But SurahDetailScreen can take initialPage.
      // We still need a SurahInfo object. We can find it from the surah ID.
      _navigateToLastRead(lastRead);
    } else {
      // First time: Go to Page 1 (Fatiha)
      _navigateToPage1();
    }
  }

  void _navigateToLastRead(Map<String, int> lastRead) {
    // Find surah info
    final surahId = lastRead['surah']!;
    // We need to wait for _surahs to load?
    // Or we can just use static data if _surahs not loaded yet.
    // _surahs might be empty here since _loadSurahs is async.
    // Let's use database service or static data to get SurahInfo.

    // Easier: Navigate with a placeholder or fetch sync?
    // We can iterate _surahs if loaded, or wait.
    // BUT we want instant nav.
    // Let's rely on DatabaseService or just look up in surahStaticData which is available globally?
    // surahStaticData is in data/surah_static_data.dart - need to import.

    // Actually, let's keep it simple: Wait for surahs to load?
    // No, that might delay.
    // Let's use a helper to get SurahInfo from ID.
    _getSurahAndNavigate(
      surahId,
      initialPage: lastRead['page'],
      initialAyah: lastRead['ayah'],
    );
  }

  void _navigateToPage1() {
    _getSurahAndNavigate(1);
  }

  void _getSurahAndNavigate(
    int surahId, {
    int? initialPage,
    int? initialAyah,
  }) async {
    // Get surah info from database or static list
    // Since we are in initState/PostFrame, `_surahs` might be empty.
    // Let's try to get it from DatabaseService directly or just create a minimal SurahInfo
    // if we know it works.
    // SurahDetailScreen needs SurahInfo.

    try {
      // Quick fetch
      final surahs = await DatabaseService().getSurahs();
      final surah = surahs.firstWhere((s) => s.id == surahId);

      // if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SurahDetailScreen(
            surah: surah,
            initialPage: initialPage,
            initialAyah: initialAyah,
            highlightAyah: initialAyah,
          ),
        ),
      );
    } catch (e) {
      // Fallback
    }
  }

  Future<void> _loadSurahs() async {
    try {
      final surahs = await DatabaseService().getSurahs();

      if (mounted) {
        setState(() {
          _surahs = surahs;
          _filteredSurahs = surahs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _filterSurahs(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredSurahs = _surahs;
      } else {
        _filteredSurahs = _surahs
            .where(
              (surah) =>
                  surah.nameAr.contains(query) ||
                  surah.nameEn.toLowerCase().contains(query.toLowerCase()) ||
                  surah.id.toString() == query,
            )
            .toList();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppConstants.backgroundDark,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded),
        color: AppConstants.textPrimary,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(
        LocaleHelper.isArabic ? 'القرآن الكريم' : 'QURAN',
        style: TextStyle(
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: LocaleHelper.isArabic ? 0 : 2,
          color: AppConstants.textPrimary,
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.bookmarks_rounded),
          color: AppConstants.textSecondary,
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const BookmarksScreen())),
        ),
        IconButton(
          icon: const Icon(Icons.search_rounded),
          color: AppConstants.textSecondary,
          onPressed: _showSearchDialog,
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppConstants.primaryGreen),
      );
    }

    if (_error != null) {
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
                color: AppConstants.textPrimary.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _error = null;
                });
                _loadSurahs();
              },
              child: Text(LocaleHelper.isArabic ? 'إعادة المحاولة' : 'Retry'),
            ),
          ],
        ),
      );
    }

    return _buildSurahList();
  }

  Widget _buildSurahList() {
    return RefreshIndicator(
      onRefresh: _loadSurahs,
      color: AppConstants.primaryGreen,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _filteredSurahs.length,
        itemBuilder: (context, index) =>
            _buildSurahCard(_filteredSurahs[index]),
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
                    style: const TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.textPrimary,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    surah.nameEn,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: AppConstants.textSecondary,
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
                    color: AppConstants.textSecondary,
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
    ).push(MaterialPageRoute(builder: (_) => SurahDetailScreen(surah: surah)));
  }

  void _showSearchDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppConstants.backgroundMid,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppConstants.textSecondary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _searchController,
              autofocus: true,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 18,
                color: AppConstants.textPrimary,
              ),
              textDirection: LocaleHelper.isArabic
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              decoration: InputDecoration(
                hintText: LocaleHelper.isArabic
                    ? 'ابحث عن سورة...'
                    : 'Search surah...',
                hintStyle: TextStyle(
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                  color: AppConstants.textSecondary.withValues(alpha: 0.5),
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppConstants.textSecondary,
                ),
                filled: true,
                fillColor: AppConstants.backgroundDark,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (query) {
                _filterSurahs(query);
                Navigator.pop(context);
              },
              onSubmitted: (query) {
                _filterSurahs(query);
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

/// Model for Surah information
