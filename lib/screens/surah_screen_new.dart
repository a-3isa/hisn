import 'package:flutter/material.dart';

import 'package:hisn/services/storage_service.dart';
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
          await StorageService.saveLastReadPosition(
            surah: surah,
            ayah: ayah,
            page: page,
          );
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
                    const Text(
                      'Marked as last read',
                      style: TextStyle(fontWeight: FontWeight.w500),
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
