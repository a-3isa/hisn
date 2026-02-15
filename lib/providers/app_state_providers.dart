// lib/providers/app_state_providers.dart
// Riverpod providers for progress, settings, and last-read chunk.
// Used by HomeScreen, SettingsScreen, and other Riverpod-migrated screens.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_settings.dart';
import '../models/content_item.dart';
import '../models/quran_verse.dart';
import '../services/database_service.dart';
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
  final lastRead = await StorageService.loadLastReadPositionFresh();
  if (lastRead == null) {
    return (chunk: null, verse: null);
  }
  final surah = lastRead['surah']!;
  final ayah = lastRead['ayah']!;
  final results = await Future.wait([
    DatabaseService().getChunk(surah, ayah),
    DatabaseService().getAyah(surah, ayah),
  ]);
  return (
    chunk: results[0] as ContentItem?,
    verse: results[1] as QuranVerse?,
  );
});
