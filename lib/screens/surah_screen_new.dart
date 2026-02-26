import 'dart:io' show Platform;
import 'package:flutter/material.dart';

import 'package:hisn/data/surah_static_data.dart';
import 'package:hisn/services/app_monitor_service.dart';
import 'package:hisn/services/content_scheduler.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:hisn/utils/locale_helper.dart';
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
  late final int _initialPageNumber;

  int _resolveInitialPageNumber() {
    final page = widget.pageNumber;
    if (page != null && page > 0) return page;

    final surah = widget.surahNumber;
    if (surah != null && surah > 0) {
      for (final item in surahStaticData) {
        final id = item['id'] as int?;
        if (id == surah) {
          final startPage = item['page'] as int?;
          if (startPage != null && startPage > 0) return startPage;
          break;
        }
      }
    }

    return 1;
  }

  @override
  void initState() {
    super.initState();
    _initialPageNumber = _resolveInitialPageNumber();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Page opens directly at target via pageIndex below.
      // Here we only apply temporary ayah highlight when available.
      if (widget.ayahUQNum != null && widget.ayahUQNum! > 0) {
        final ayahUQ = widget.ayahUQNum!;
        QuranCtrl.instance.toggleAyahSelection(ayahUQ);
        Future.delayed(const Duration(seconds: 3), () {
          if (!mounted) return;
          QuranCtrl.instance.toggleAyahSelection(ayahUQ);
        });
      }
    });

    // Wire up the "save last read" callback for the ayah menu button
    QuranCtrl.instance.onSaveLastRead =
        ({required int surah, required int ayah, required int page}) async {
          await StorageService.setLastReadFromVerse(surah: surah, ayah: ayah);
          await _syncSchedulerAfterManualMark();
          if (!mounted) return;

          // Get surah name for the SnackBar
          final surahs = QuranCtrl.instance.state.surahs;
          final surahName =
              surahs.isNotEmpty && surah > 0 && surah <= surahs.length
              ? surahs[surah - 1].arabicName
              : 'سورة $surah';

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
                  Expanded(
                    child: Text(
                      '$surahName - ${LocaleHelper.isArabic ? 'آية' : 'Ayah'} $ayah',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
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
        };
  }

  Future<void> _syncSchedulerAfterManualMark() async {
    if (Platform.isAndroid) {
      // Native coordinator applies manual reset and triggers Flutter refill.
      return;
    }
    try {
      await ContentScheduler().scheduleNextQuranContent(force: true);
      await StorageService.notifyNativeQuranPositionUpdated();
      final refreshed = StorageService.getNextScheduledContent();
      if (refreshed != null) {
        await AppMonitorService().syncAyahDataToAppGroup(refreshed);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    // Last-read should only change through explicit user action from ayah menu.
    QuranCtrl.instance.onSaveLastRead = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    return QuranLibraryScreen(
      parentContext: context,
      isDark: isDark,
      appLanguageCode: 'ar',
      pageIndex: _initialPageNumber - 1,
      ayahSelectedBackgroundColor: primaryColor.withValues(alpha: .2),
      ayahIconColor: primaryColor,
      backgroundColor: isDark
          ? Theme.of(context).scaffoldBackgroundColor
          : Colors.white,
      textColor: isDark ? Colors.white : Colors.black,
      onThemeToggle: () {
        setState(() => isDark = !isDark);
      },
    );
  }
}
