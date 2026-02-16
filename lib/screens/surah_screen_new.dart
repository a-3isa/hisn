import 'package:flutter/material.dart';

import 'package:hisn/services/database_service.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:hisn/utils/locale_helper.dart';
import 'package:hisn/l10n/generated/app_localizations.dart';
import 'package:quran_library/quran.dart';

class SurahScreen extends StatefulWidget {
  final int? surahNumber;
  final int? pageNumber;
  final int? ayahUQNum;

  const SurahScreen({
    super.key,
    this.surahNumber,
    this.pageNumber,
    this.ayahUQNum,
  });

  @override
  State<SurahScreen> createState() => _SurahScreenState();
}

class _SurahScreenState extends State<SurahScreen> {
  bool isDark = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 100), () {
      if (widget.pageNumber != null && widget.ayahUQNum != null) {
        QuranLibrary().jumpToAyah(widget.pageNumber!, widget.ayahUQNum!);
      } else if (widget.surahNumber != null) {
        QuranLibrary().jumpToSurah(widget.surahNumber!);
      }
    });
    QuranCtrl.instance.onSaveLastRead =
        ({required int surah, required int ayah, required int page}) async {
          await StorageService.setLastReadFromVerse(surah: surah, ayah: ayah);
          if (mounted) {
            ScaffoldMessenger.of(context).clearSnackBars();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: Theme.of(context).colorScheme.onPrimary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      AppLocalizations.of(context)?.markedAsLastRead ??
                          (LocaleHelper.isArabic
                              ? 'تم التحديد كآخر موضع قراءة'
                              : 'Marked as last read'),
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                backgroundColor: Theme.of(context).colorScheme.primary,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                margin: const EdgeInsets.all(16),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        };
  }

  @override
  void dispose() {
    _saveCurrentPositionOnExit();
    super.dispose();
  }

  Future<void> _saveCurrentPositionOnExit() async {
    try {
      final page = QuranCtrl.instance.state.currentPageNumber.value;
      if (page < 1) return;
      final verses = await DatabaseService().getVersesForPage(page);
      if (verses.isEmpty) return;
      final v = verses.first;
      await StorageService.setLastReadFromVerse(
        surah: v.surahNumber,
        ayah: v.ayaNumber,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return QuranLibraryScreen(
      parentContext: context,
      isDark: isDark,
      onThemeChanged: () {
        setState(() {
          isDark = !isDark;
        });
      },
      appLanguageCode: 'ar',
      ayahSelectedBackgroundColor: Theme.of(
        context,
      ).colorScheme.primary.withValues(alpha: .2),
      ayahIconColor: Theme.of(context).colorScheme.primary,
      backgroundColor: isDark
          ? Theme.of(context).scaffoldBackgroundColor
          : Colors.white,
      textColor: isDark ? Colors.white : Colors.black,
    );
  }
}
