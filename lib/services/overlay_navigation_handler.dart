// lib/services/overlay_navigation_handler.dart
// Testable overlay navigation from native (e.g. "Keep Reading" on Android).

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../utils/error_handler.dart';

import 'database_service.dart';
import '../data/surah_static_data.dart';
import '../repositories/quran_index_repository.dart';
import '../models/adhkar_category.dart';
import '../screens/adhkar_detail_screen.dart';
import '../screens/home_screen.dart';
import '../screens/surah_screen_new.dart';

/// Handles navigation from overlay (native) to Quran or Adhkar screens.
/// Extracted for testability.
///
/// T046: Receives events via native→Flutter (event bus style); no shared mutable state.
class OverlayNavigationHandler {
  /// [navigator] must not be null when calling this.
  /// [contextForSnackBar] used for showing SnackBar on errors; can be null.
  static Future<void> handleNavigation(
    Map<String, dynamic> args, {
    required NavigatorState? navigator,
    BuildContext? contextForSnackBar,
  }) async {
    if (navigator == null) {
      if (kDebugMode) {
        debugPrint('[OverlayNav] Navigator is null');
      }
      return;
    }

    final contentType = args['contentType'] as String?;

    if (contentType == 'quran') {
      ErrorHandler.setKey('current_screen', 'quran');
      await _navigateToQuran(args, navigator, contextForSnackBar);
      return;
    }
    if (contentType == 'supplication' ||
        contentType == 'adhkar' ||
        contentType == 'hisn') {
      ErrorHandler.setKey('current_screen', 'adhkar_detail');
      await _navigateToAdhkar(args, navigator, contextForSnackBar);
      return;
    }

    if (kDebugMode) {
      debugPrint('[OverlayNav] Unknown content type: $contentType');
    }
    ErrorHandler.setKey('current_screen', 'home');
    _navigateToHome(navigator);
  }

  static int _surahStartPage(int surahId) {
    final entry = surahStaticData.firstWhere(
      (s) => s['id'] == surahId,
      orElse: () => const {},
    );
    return (entry['page'] as int?) ?? 0;
  }

  /// FR-005: Navigate to home when content is invalid/unavailable (no crash, no SnackBar).
  static void _navigateToHome(NavigatorState navigator) {
    try {
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (route) => false,
      );
    } catch (e) {
      ErrorHandler.logError(
        '[OverlayNav] Fallback to home failed: $e',
        error: e,
      );
    }
  }

  static Future<void> _navigateToQuran(
    Map<String, dynamic> args,
    NavigatorState navigator,
    BuildContext? contextForSnackBar,
  ) async {
    final rawSurahId = args['surahId'] as int?;
    final rawAyahNum = args['ayahNum'] as int?;
    final endSurahNum = args['endSurahNum'] as int?;
    final endAyahNum = args['endAyahNum'] as int?;

    // Prefer end-of-chunk anchor so cross-surah chunks resolve to the correct page.
    final surahId = (endSurahNum != null && endSurahNum > 0) ? endSurahNum : rawSurahId;
    final ayahNum = (endAyahNum != null && endAyahNum > 0) ? endAyahNum : rawAyahNum;

    if (kDebugMode) {
      debugPrint(
        '[OverlayNav] anchor: surah=$surahId ayah=$ayahNum '
        '(raw=$rawSurahId:$rawAyahNum end=$endSurahNum:$endAyahNum)',
      );
    }

    if (surahId == null || surahId <= 0) {
      _navigateToHome(navigator);
      return;
    }

    try {
      // T027: Prefer chunk-based navigation (same as HomeScreen) for "Go to Source"
      int targetPage;
      int? ayahUniqueId;

      if (ayahNum != null && ayahNum > 0) {
        final chunk = await QuranIndexRepository().getChunk(surahId, ayahNum);
        if (chunk != null && chunk.page != null && chunk.ayahUQnumber != null) {
          targetPage = chunk.page!;
          ayahUniqueId = chunk.ayahUQnumber;
          if (kDebugMode) {
            debugPrint(
              '[OverlayNav] Quran (chunk): surah=$surahId page=$targetPage ayahUQ=$ayahUniqueId',
            );
          }
        } else {
          final verse = await QuranIndexRepository().getAyah(surahId, ayahNum);
          if (verse != null) {
            targetPage = verse.page;
            ayahUniqueId = verse.id;
          } else {
            targetPage = _surahStartPage(surahId);
          }
        }
      } else {
        final startPage = _surahStartPage(surahId);
        if (startPage == 0) {
          if (kDebugMode) {
            debugPrint('[OverlayNav] SurahInfo not found for id $surahId');
          }
          _navigateToHome(navigator);
          return;
        }
        targetPage = startPage;
      }

      if (kDebugMode) {
        debugPrint(
          '[OverlayNav] Quran: surah=$surahId page=$targetPage ayahUQ=$ayahUniqueId',
        );
      }

      // External entry points (overlay/notification) should not preserve
      // stale in-app stack from previous sessions.
      await navigator.pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              SurahScreen(pageNumber: targetPage, ayahUQNum: ayahUniqueId),
          maintainState: false,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
        (route) => route.isFirst,
      );
    } catch (e) {
      ErrorHandler.logError('[OverlayNav] Navigation error: $e', error: e);
      _navigateToHome(navigator);
    }
  }

  static Future<void> _navigateToAdhkar(
    Map<String, dynamic> args,
    NavigatorState navigator,
    BuildContext? contextForSnackBar,
  ) async {
    final categoryName = args['categoryName'] as String?;
    final adhkarId = args['adhkarId'] as int?;

    if (kDebugMode) {
      debugPrint(
        '[OverlayNav] Adhkar: adhkarId=$adhkarId, categoryName=$categoryName',
      );
    }

    try {
      AdhkarCategory? category;

      if (adhkarId != null && adhkarId > 0) {
        category = await DatabaseService().getCategoryForAdhkar(adhkarId);
        if (kDebugMode) {
          debugPrint('[OverlayNav] Category by adhkarId: ${category?.nameAr}');
        }
      }
      if (category == null && categoryName != null) {
        if (kDebugMode) {
          debugPrint('[OverlayNav] Fallback category name: $categoryName');
        }
        category = await DatabaseService().getCategoryByName(categoryName);
      }

      if (category != null) {
        await navigator.pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (context) => AdhkarDetailScreen(category: category!),
          ),
          (route) => route.isFirst,
        );
      } else {
        if (kDebugMode) {
          debugPrint('[OverlayNav] Category not found');
        }
        _navigateToHome(navigator);
      }
    } catch (e) {
      ErrorHandler.logError('[OverlayNav] Navigation error: $e', error: e);
      _navigateToHome(navigator);
    }
  }
}
