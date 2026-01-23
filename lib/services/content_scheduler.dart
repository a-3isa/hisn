// lib/services/content_scheduler.dart
// Content scheduling service for "Stay & Still" instant content display
// Enhanced to sync with user's last-read Quran position

import 'package:flutter/foundation.dart';

import '../models/content_item.dart';
import 'storage_service.dart';
import 'database_service.dart';

import 'content_manager.dart';

/// ContentScheduler pre-selects content to be displayed on the next overlay.
/// This enables instant content display without any async loading delay.
///
/// Now syncs with the user's last-read Quran position so overlay progress
/// matches the home screen's "Continue Reading" card.
class ContentScheduler {
  /// Singleton instance
  static final ContentScheduler _instance = ContentScheduler._internal();
  factory ContentScheduler() => _instance;
  ContentScheduler._internal();

  /// Recently shown content IDs to avoid repetition (loaded lazily)
  List<String>? _recentlyShown;

  /// Schedule the next content to be displayed.
  /// Should be called after each overlay display or during app initialization.
  ///
  /// [force] - If true, schedules new content even if content already exists.
  Future<void> scheduleNextContent({bool force = false}) async {
    // Skip if content already scheduled (unless forced)
    if (!force && hasScheduledContent()) {
      if (kDebugMode) {
        print('[ContentScheduler] Content already scheduled, skipping.');
      }
      return;
    }

    if (kDebugMode) print('[ContentScheduler] 📅 Scheduling next content...');

    // Lazy load recently shown IDs
    _recentlyShown ??= _loadRecentlyShown();

    try {
      // First, try to get content from the user's last-read Quran position
      final lastReadContent = await _getLastReadQuranContent();
      if (lastReadContent != null) {
        // Save to storage for instant access
        await StorageService.saveNextScheduledContent(lastReadContent);

        if (kDebugMode) {
          print(
            '[ContentScheduler] ✅ Scheduled from last read: ${lastReadContent.id}',
          );
        }
        return;
      }

      // Fallback: Use cached content from ContentManager (populated from DB)
      final allContent = ContentManager().allContent;

      if (allContent.isEmpty) {
        if (kDebugMode) {
          print('[ContentScheduler] ⚠️ No content available to schedule');
        }
        return;
      }

      // Select content using sequential criteria
      final selected = _selectContent(allContent);

      // Save to storage for instant access
      await StorageService.saveNextScheduledContent(selected);

      if (kDebugMode) {
        print(
          '[ContentScheduler] ✅ Scheduled: ${selected.id} (${selected.type})',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        print('[ContentScheduler] ❌ Error scheduling content: $e');
      }
    }
  }

  /// Get content from the user's last-read Quran position.
  /// This syncs the overlay with the home screen's "Continue Reading" card.
  /// Returns null if no last-read position is set.
  Future<ContentItem?> _getLastReadQuranContent() async {
    try {
      final lastRead = StorageService.loadLastReadPosition();
      if (lastRead == null) {
        if (kDebugMode) {
          print('[ContentScheduler] No last-read position found');
        }
        return null;
      }

      final surah = lastRead['surah']!;
      final ayah = lastRead['ayah']!;

      if (kDebugMode) {
        print('[ContentScheduler] Fetching ayah from last read: $surah:$ayah');
      }

      // Fetch the specific ayah from database
      final verse = await DatabaseService().getAyah(surah, ayah);
      if (verse == null) {
        if (kDebugMode) {
          print('[ContentScheduler] ⚠️ Could not fetch ayah $surah:$ayah');
        }
        return null;
      }

      // Convert QuranVerse to ContentItem for display
      final contentItem = ContentItem(
        id: 'quran_${verse.surahNumber}_${verse.ayaNumber}',
        type: 'quran',
        category: 'quran_reading',
        arabic: verse.text,
        reference: '${verse.surahName} ${verse.surahNumber}:${verse.ayaNumber}',
        length: verse.text.length > 200
            ? 'long'
            : (verse.text.length > 100 ? 'medium' : 'short'),
        tone: 'peaceful',
      );

      // Advance to the next ayah for the next overlay display
      await _advanceLastReadPosition(surah, ayah);

      return contentItem;
    } catch (e) {
      if (kDebugMode) {
        print('[ContentScheduler] ❌ Error getting last read content: $e');
      }
      return null;
    }
  }

  /// Advance the last-read position to the next ayah.
  /// This ensures subsequent overlays show the next verse in sequence.
  Future<void> _advanceLastReadPosition(int surah, int ayah) async {
    try {
      // Try to get the next ayah in the same surah
      final nextAyah = ayah + 1;
      final nextVerse = await DatabaseService().getAyah(surah, nextAyah);

      if (nextVerse != null) {
        // Next ayah exists in the same surah
        await StorageService.saveLastReadPosition(
          surah: surah,
          ayah: nextAyah,
          page: nextVerse.page,
        );
        if (kDebugMode) {
          print('[ContentScheduler] Advanced to $surah:$nextAyah');
        }
      } else {
        // End of surah, move to next surah
        final nextSurah = surah + 1;
        if (nextSurah <= 114) {
          final firstAyahOfNext = await DatabaseService().getAyah(nextSurah, 1);
          if (firstAyahOfNext != null) {
            await StorageService.saveLastReadPosition(
              surah: nextSurah,
              ayah: 1,
              page: firstAyahOfNext.page,
            );
            if (kDebugMode) {
              print('[ContentScheduler] Advanced to next surah $nextSurah:1');
            }
          }
        } else {
          // End of Quran, wrap to beginning
          final firstAyah = await DatabaseService().getAyah(1, 1);
          if (firstAyah != null) {
            await StorageService.saveLastReadPosition(
              surah: 1,
              ayah: 1,
              page: firstAyah.page,
            );
            if (kDebugMode) {
              print('[ContentScheduler] Wrapped to beginning of Quran');
            }
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('[ContentScheduler] ⚠️ Error advancing position: $e');
      }
      // Non-fatal error, just continue
    }
  }

  /// Load recently shown IDs from storage (called once)
  List<String> _loadRecentlyShown() {
    try {
      final ids = StorageService.getRecentlyShownIds();
      if (kDebugMode) {
        print('[FrequencyManager] Loaded ${ids.length} recently shown IDs');
      }
      return ids;
    } catch (e) {
      if (kDebugMode) {
        print('[FrequencyManager] Error loading recently shown: $e');
      }
      return [];
    }
  }

  /// Select content sequentially based on stored index.
  /// Content is selected in order from the list, wrapping around when complete.
  /// This is the fallback when no last-read position is available.
  ContentItem _selectContent(List<ContentItem> allContent) {
    // Get current index from storage
    int currentIndex = StorageService.getContentIndex();

    // Ensure index is within bounds
    if (currentIndex >= allContent.length) {
      currentIndex = 0; // Wrap around to start
    }

    // Select content at current index
    final selected = allContent[currentIndex];

    // Increment and save index for next time
    final nextIndex = (currentIndex + 1) % allContent.length;
    StorageService.saveContentIndex(nextIndex);

    if (kDebugMode) {
      print(
        '[ContentScheduler] Sequential selection: index $currentIndex -> ${selected.id} (${selected.type})',
      );
    }

    return selected;
  }

  /// Check if content is already scheduled for the next overlay.
  bool hasScheduledContent() {
    return StorageService.hasScheduledContent();
  }

  /// Get the currently scheduled content (sync).
  ContentItem? getScheduledContent() {
    return StorageService.getNextScheduledContent();
  }

  // NOTE: Removed deprecated alias methods initializeIfNeeded() and ensureContentScheduled()
  // Use scheduleNextContent() directly instead
}
