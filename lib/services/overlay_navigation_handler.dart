// lib/services/overlay_navigation_handler.dart
// Testable overlay navigation from native (e.g. "Keep Reading" on Android).

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'database_service.dart';
import '../models/adhkar_category.dart';
import '../screens/adhkar_detail_screen.dart';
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
      await _navigateToQuran(args, navigator, contextForSnackBar);
      return;
    }
    if (contentType == 'supplication' ||
        contentType == 'adhkar' ||
        contentType == 'hisn') {
      await _navigateToAdhkar(args, navigator, contextForSnackBar);
      return;
    }

    if (kDebugMode) {
      debugPrint('[OverlayNav] Unknown content type: $contentType');
    }
    if (contextForSnackBar != null) {
      ScaffoldMessenger.of(contextForSnackBar).showSnackBar(
        SnackBar(
          content: Text('Unknown content type: $contentType'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  static Future<void> _navigateToQuran(
    Map<String, dynamic> args,
    NavigatorState navigator,
    BuildContext? contextForSnackBar,
  ) async {
    final surahId = args['surahId'] as int?;
    final ayahNum = args['ayahNum'] as int?;

    if (surahId == null || surahId <= 0) return;

    try {
      // T027: Prefer chunk-based navigation (same as HomeScreen) for "Go to Source"
      int targetPage;
      int? ayahUniqueId;

      if (ayahNum != null && ayahNum > 0) {
        final chunk = await DatabaseService().getChunk(surahId, ayahNum);
        if (chunk != null &&
            chunk.page != null &&
            chunk.ayahUQnumber != null) {
          targetPage = chunk.page!;
          ayahUniqueId = chunk.ayahUQnumber;
          if (kDebugMode) {
            debugPrint(
              '[OverlayNav] Quran (chunk): surah=$surahId page=$targetPage ayahUQ=$ayahUniqueId',
            );
          }
        } else {
          final verse = await DatabaseService().getAyah(surahId, ayahNum);
          if (verse != null) {
            targetPage = verse.page;
            ayahUniqueId = verse.id;
          } else {
            final surahInfo = await DatabaseService().getSurahInfo(surahId);
            targetPage = surahInfo?.startPage ?? 1;
          }
        }
      } else {
        final surahInfo = await DatabaseService().getSurahInfo(surahId);
        if (surahInfo == null) {
          if (kDebugMode) {
            debugPrint('[OverlayNav] SurahInfo not found for id $surahId');
          }
          if (contextForSnackBar != null && contextForSnackBar.mounted) {
            ScaffoldMessenger.of(contextForSnackBar).showSnackBar(
              SnackBar(content: Text('Error: Surah $surahId not found')),
            );
          }
          return;
        }
        targetPage = surahInfo.startPage;
      }

      if (kDebugMode) {
        debugPrint(
          '[OverlayNav] Quran: surah=$surahId page=$targetPage ayahUQ=$ayahUniqueId',
        );
      }

      await navigator.push(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => SurahScreen(
            pageNumber: targetPage,
            ayahUQNum: ayahUniqueId,
          ),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[OverlayNav] Navigation error: $e');
      }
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
        await navigator.push(
          MaterialPageRoute(
            builder: (context) => AdhkarDetailScreen(category: category!),
          ),
        );
      } else {
        if (kDebugMode) {
          debugPrint('[OverlayNav] Category not found');
        }
        if (contextForSnackBar != null && contextForSnackBar.mounted) {
          ScaffoldMessenger.of(contextForSnackBar).showSnackBar(
            const SnackBar(
              content: Text('Category not found'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[OverlayNav] Navigation error: $e');
      }
    }
  }
}
