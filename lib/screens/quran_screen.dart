// lib/screens/quran_screen.dart
// Screen for browsing Quran surahs and pages

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hisn/screens/bookmarks_screen.dart';
import 'package:hisn/screens/surah_screen_new.dart';

import '../models/surah_info.dart';
import '../services/database_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import 'surah_detail_screen.dart';

/// QuranScreen displays all 114 surahs in a beautiful list layout.
class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  List<SurahInfo> _surahs = [];

  bool _isLoading = true;
  bool _isFetching = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cached = DatabaseService().cachedSurahs;
    if (cached != null && cached.isNotEmpty) {
      _surahs = cached;
      _isLoading = false;
    } else {
      _loadSurahs();
    }
  }

  Future<void> _loadSurahs() async {
    // Guard against multiple calls
    if (_isFetching) return;

    _isFetching = true;

    if (mounted && _surahs.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    int retryCount = 0;
    const maxRetries = 3;

    while (retryCount < maxRetries) {
      try {
        debugPrint(
          '[${DateTime.now()}] [QuranScreen] Loading surahs (Attempt ${retryCount + 1}/$maxRetries)...',
        );

        // Formerly called waitForInitialization() here.
        // We now rely on getSurahs() to lazily load only the Quran DB.
        // This prevents blocking on Hisn DB if it's having issues.

        // INCREASED TIMEOUT: 30 seconds to allow for DB copy on first run/slow devices
        final surahs = await DatabaseService().getSurahs().timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            throw TimeoutException('Loading surahs timed out');
          },
        );

        if (mounted) {
          setState(() {
            _surahs = surahs;
            _isLoading = false;
            _error = null;
          });
        }
        debugPrint(
          '[${DateTime.now()}] [QuranScreen] Surahs loaded successfully',
        );
        _isFetching = false;
        return; // Success
      } on TimeoutException catch (e) {
        debugPrint('[${DateTime.now()}] [QuranScreen] Timeout: $e');
        if (retryCount >= maxRetries - 1) {
          _handleError('Connection timed out. Please try again.', e);
          break;
        }
      } catch (e) {
        debugPrint(
          '[${DateTime.now()}] [QuranScreen] Error loading surahs: $e',
        );
        if (retryCount >= maxRetries - 1) {
          _handleError(e.toString(), e);
          break;
        }
      }

      // Exponential backoff: 1s, 2s, 4s...
      final delay = Duration(seconds: 1 << retryCount);
      debugPrint(
        '[${DateTime.now()}] [QuranScreen] Retrying in ${delay.inSeconds}s...',
      );
      await Future.delayed(delay);
      retryCount++;

      // Attempt to reset DB init on retry if it was a timeout/error
      DatabaseService().retryInitialization();
    }
    _isFetching = false;
  }

  void _handleError(String message, Object error) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    super.dispose();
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
    return AppBar(
      backgroundColor: theme.appBarTheme.backgroundColor,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded),
        color: theme.textTheme.bodyLarge?.color,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(
        LocaleHelper.isArabic ? 'القرآن الكريم' : 'QURAN',
        style: TextStyle(
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: LocaleHelper.isArabic ? 0 : 2,
          color: theme.textTheme.bodyLarge?.color,
        ),
      ),
      actions: [
        IconButton(
          padding: EdgeInsets.symmetric(horizontal: 30),
          iconSize: 30,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BookmarksScreen()),
            );
          },
          icon: Icon(Icons.bookmark),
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
                color: Theme.of(
                  context,
                ).textTheme.bodyLarge?.color?.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                DatabaseService().retryInitialization();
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
        itemCount: _surahs.length,
        itemBuilder: (context, index) => _buildSurahCard(_surahs[index]),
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
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SurahScreen(surahNumber: surah.id)),
    );
    // ).push(MaterialPageRoute(builder: (_) => SurahDetailScreen(surah: surah)));
  }
}

/// Model for Surah information
