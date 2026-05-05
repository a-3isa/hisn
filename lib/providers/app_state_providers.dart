// lib/providers/app_state_providers.dart
// Riverpod providers for progress, settings, and last-read chunk.
// Used by HomeScreen, SettingsScreen, and other Riverpod-migrated screens.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_settings.dart';
import '../models/content_item.dart';
import '../models/quran_verse.dart';
import '../repositories/quran_index_repository.dart';
import '../services/storage_service.dart';

/// Provider for the settings ValueNotifier.
/// Use with ValueListenableBuilder for reactivity when settings change.
/// Example: final notifier = ref.watch(settingsNotifierProvider);
///          return ValueListenableBuilder(valueListenable: notifier, ...)
final settingsNotifierProvider = Provider<ValueNotifier<AppSettings>>((ref) {
  return StorageService.settingsNotifier;
});

/// Provider for last-read position (surah, ayah) from storage.
/// Used for Quran progress sync. Invalidates when user sets last read or returns from reader.
final progressProvider =
    FutureProvider.autoDispose<Map<String, int>?>((ref) async {
  return StorageService.loadLastReadPositionFresh();
});

/// Record for last-read card data (chunk + verse).
typedef LastReadCardData = ({ContentItem? chunk, QuranVerse? verse});

/// Provider for the last-read chunk and verse for "Continue Reading" card.
/// Fetches both in one call. Invalidates when progress changes (e.g. didPopNext).
final lastReadCardProvider =
    FutureProvider.autoDispose<LastReadCardData>((ref) async {
  Future<LastReadCardData> lookup(Map<String, int> pos) async {
    final surah = pos['surah']!;
    final ayah = pos['ayah']!;
    final results = await Future.wait([
      QuranIndexRepository().getChunk(surah, ayah),
      QuranIndexRepository().getAyah(surah, ayah),
    ]);
    return (
      chunk: results[0] as ContentItem?,
      verse: results[1] as QuranVerse?,
    );
  }

  // 1. Try native-fresh position.
  final freshPos = await StorageService.loadLastReadPositionFresh();
  if (freshPos != null) {
    final data = await lookup(freshPos);
    if (data.chunk != null && data.verse != null) return data;
    if (kDebugMode) {
      debugPrint(
        '[lastReadCardProvider] fresh lookup surah=${freshPos['surah']} ayah=${freshPos['ayah']} '
        'resolved chunk=${data.chunk != null} verse=${data.verse != null} — trying cache fallback',
      );
    }
  } else if (kDebugMode) {
    debugPrint('[lastReadCardProvider] fresh native position null — trying cache fallback');
  }

  // 2. Fall back to locally cached Hive values (written whenever user reads or overlay advances).
  final cachedPos = StorageService.loadLastReadPositionCached();
  if (cachedPos != null) {
    final data = await lookup(cachedPos);
    if (kDebugMode) {
      debugPrint(
        '[lastReadCardProvider] cache fallback surah=${cachedPos['surah']} ayah=${cachedPos['ayah']} '
        'resolved chunk=${data.chunk != null} verse=${data.verse != null}',
      );
    }
    return data;
  }

  return (chunk: null, verse: null);
});
