import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/quran_verse.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import '../l10n/generated/app_localizations.dart';

import '../repositories/quran_index_repository.dart';
import 'surah_screen_new.dart';

class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key});

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  List<QuranVerse> _bookmarks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBookmarks();
  }

  Future<void> _loadBookmarks() async {
    final bookmarks = StorageService.loadBookmarks();
    if (mounted) {
      setState(() {
        _bookmarks = bookmarks;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      appBar: AppBar(
        backgroundColor: AppConstants.backgroundDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          color: AppConstants.textPrimary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          LocaleHelper.isArabic ? 'الآيات المحفوظة' : 'Saved Verses',
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppConstants.textPrimary,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppConstants.primaryGreen,
              ),
            )
          : _bookmarks.isEmpty
          ? _buildEmptyState()
          : _buildBookmarksList(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.bookmark_border_rounded,
            size: 64,
            color: AppConstants.textSecondary.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            LocaleHelper.isArabic
                ? 'لا توجد محفوظات حتى الآن'
                : 'No bookmarks yet',
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 16,
              color: AppConstants.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookmarksList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _bookmarks.length,
      itemBuilder: (context, index) {
        final verse = _bookmarks[index];
        return Dismissible(
          key: Key('${verse.surahNumber}_${verse.ayaNumber}'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            color: AppConstants.error,
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          onDismissed: (_) async {
            final messenger = ScaffoldMessenger.of(context);
            final l10n = AppLocalizations.of(context);
            await StorageService.removeBookmark(verse);
            // Verify removal by reloading or manual removal from list
            if (!mounted) return;

            setState(() {
              _bookmarks.removeAt(index);
            });
            messenger.showSnackBar(
              // Falls back safely if localization is temporarily unavailable.
              SnackBar(
                content: Text(
                  l10n?.bookmarkRemoved ??
                      (LocaleHelper.isArabic
                          ? 'تم حذف المحفوظة'
                          : 'Bookmark removed'),
                ),
              ),
            );
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppConstants.backgroundMid,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppConstants.textSecondary.withValues(alpha: 0.1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppConstants.primaryGreen.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${verse.surahName} : ${verse.ayaNumber}',
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontWeight: FontWeight.bold,
                          color: AppConstants.primaryGreen,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.menu_book, size: 20),
                          color: AppConstants.textSecondary,
                          tooltip: LocaleHelper.isArabic
                              ? 'التفسير'
                              : 'Tafseer',
                          onPressed: () => _showTafseer(context, verse),
                        ),
                        IconButton(
                          icon: const Icon(Icons.arrow_forward, size: 20),
                          color: AppConstants.textSecondary,
                          tooltip: LocaleHelper.isArabic
                              ? 'اذهب للصفحة'
                              : 'Go to Page',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                maintainState: false,
                                builder: (context) => SurahScreen(
                                  pageNumber: verse.page,
                                  ayahUQNum: verse.id,
                                ),
                              ),
                            );
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 20),
                          color: AppConstants.textSecondary,
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(
                                text:
                                    '${verse.text} [${verse.surahName}:${verse.ayaNumber}]',
                              ),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppLocalizations.of(
                                        context,
                                      )?.copiedToClipboard ??
                                      (LocaleHelper.isArabic
                                          ? 'تم النسخ إلى الحافظة'
                                          : 'Copied to clipboard'),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  verse.text,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 20,
                    height: 1.8,
                    color: AppConstants.textPrimary,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showTafseer(BuildContext context, QuranVerse verse) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: AppConstants.backgroundDark,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppConstants.textSecondary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.menu_book,
                      color: AppConstants.primaryGreen,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            LocaleHelper.isArabic ? 'التفسير' : 'Tafseer',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              color: AppConstants.textSecondary,
                            ),
                          ),
                          Text(
                            '${verse.surahName} : ${verse.ayaNumber}',
                            style: const TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      color: AppConstants.textSecondary,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(color: AppConstants.divider),
              // Content
              Expanded(
                child: FutureBuilder<String?>(
                  future: QuranIndexRepository().getTafseer(
                    verse.surahNumber,
                    verse.ayaNumber,
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppConstants.primaryGreen,
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          LocaleHelper.isArabic
                              ? 'تعذر تحميل التفسير'
                              : 'Error loading Tafseer',
                          style: const TextStyle(color: AppConstants.error),
                        ),
                      );
                    }

                    final tafseer = snapshot.data;
                    if (tafseer == null) {
                      return Center(
                        child: Text(
                          LocaleHelper.isArabic
                              ? 'التفسير غير متاح'
                              : 'Tafseer not available',
                          style: const TextStyle(
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      );
                    }

                    return ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(20),
                      children: [
                        // Verse text for context
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppConstants.backgroundMid,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            verse.text,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 20,
                              height: 1.8,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Tafseer Text
                        const Text(
                          'التفسير الميسر',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppConstants.primaryGreen,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          tafseer,
                          textAlign: TextAlign.justify,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 18,
                            height: 1.8,
                            color: AppConstants.textPrimary,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
