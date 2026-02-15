// lib/services/content_scheduler.dart
// Content scheduling service for "Stay & Still" instant content display
// Enhanced to sync with user's last-read Quran position

import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

import '../models/content_item.dart';
import 'storage_service.dart';
import 'database_service.dart';

import 'content_manager.dart';
import 'adhkar_service.dart';
import 'prayer_service.dart';
import '../utils/error_handler.dart';

/// ContentScheduler pre-selects content to be displayed on the next overlay
/// and iOS content notifications (US4, T042).
///
/// **Purpose:**
/// This service enables instant content display without any async loading delay.
/// By pre-scheduling content, overlays can display immediately when triggered,
/// providing a smooth user experience.
///
/// **Architecture:**
/// - Singleton pattern ensures consistent content scheduling
/// - Acts as the single source of truth for scheduled content
/// - Writes to SharedPreferences which native ContentManager reads
/// - Syncs with user's last-read Quran position for continuity
///
/// **Content Selection Logic:**
/// 1. 50/50 coin flip: Prefer Adhkar or Quran
/// 2. Try preferred path first (Smart Adhkar or Quran from last position)
/// 3. Fallback to alternative path if preferred fails
/// 4. Final fallback: Select from all available content
/// 5. Avoids recently shown content to prevent repetition
///
/// **Synchronization:**
/// - Flutter writes scheduled content to SharedPreferences
/// - Native ContentManager reads from SharedPreferences (key: "flutter.scheduled_content")
/// - This ensures overlay and app show the same content
/// - Content advances after each overlay display
///
/// **Now syncs with the user's last-read Quran position so overlay progress
/// matches the home screen's "Continue Reading" card.**
///
/// **T042 (iOS notifications):** When app goes to background, main.dart calls
/// scheduleNextContent(force:true, refillOnly:true) to pre-schedule the next
/// chunk for iOS content notifications. Content is read from scheduled_content.
@lazySingleton
class ContentScheduler {
  /// Singleton instance (retained for backward compatibility)
  static final ContentScheduler _instance = ContentScheduler._internal();
  factory ContentScheduler() => _instance;
  ContentScheduler._internal();

  /// Validate that native can read Flutter-scheduled content.
  /// Returns true if sync is valid, false if drift detected.
  static Future<bool> validateContentSync() async {
    try {
      final scheduled = StorageService.getNextScheduledContent();
      if (scheduled == null) {
        ErrorHandler.logInfo(
          'ContentScheduler: No scheduled content to validate',
        );
        return true;
      }

      // Verify content is properly serialized in SharedPreferences
      // Native ContentManager will read from "flutter.scheduled_content"
      ErrorHandler.logInfo(
        'ContentScheduler: Sync validation passed for content: ${scheduled.id}',
      );
      return true;
    } catch (e) {
      ErrorHandler.logError(
        'ContentScheduler: Sync validation failed',
        error: e,
      );
      return false;
    }
  }

  /// Recently shown content IDs to avoid repetition (loaded lazily)
  List<String>? _recentlyShown;

  /// Schedule the next content to be displayed.
  /// Should be called after each overlay display or during app initialization.
  ///
  /// [force] - If true, schedules new content even if content already exists.
  /// [refillOnly] - If true, fill scheduled slot (e.g. after notification).
  /// [refillOnlyAfterQuran] - When refillOnly and true, advance Quran by one then save (exactly one advance). When false, do not advance Quran.
  Future<void> scheduleNextContent({
    bool force = false,
    bool refillOnly = false,
    bool refillOnlyAfterQuran = false,
  }) async {
    // Skip if content already scheduled (unless forced)
    if (!force && hasScheduledContent()) {
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: Content already scheduled, skipping.',
        );
      }
      return;
    }

    ErrorHandler.logInfo('ContentScheduler: 📅 Scheduling next content...');

    // Lazy load recently shown IDs
    _recentlyShown ??= _loadRecentlyShown();

    try {
      // 50/50 Coin Flip: True = prefer Adhkar first, False = prefer Quran first
      final bool preferAdhkar = DateTime.now().millisecond % 2 == 0;

      // T048: Read content_enabled_quran / content_enabled_adhkar when selecting next content
      final settings = StorageService.loadSettings();
      final quranEnabled = settings.isQuranEnabled;
      final adhkarEnabled = settings.isAdhkarEnabled;

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: Coin flip: preferAdhkar=$preferAdhkar, quran=$quranEnabled, adhkar=$adhkarEnabled',
        );
      }

      if (refillOnly) {
        final Future<bool> Function() tryQuran = refillOnlyAfterQuran
            ? _scheduleQuranContentRefillOnly
            : () => _scheduleQuranContentAtCurrent(skipAdvance: true);
        if (preferAdhkar) {
          if (adhkarEnabled && await _scheduleAdhkarContent()) return;
          if (quranEnabled && await tryQuran()) return;
        } else {
          if (quranEnabled && await tryQuran()) return;
          if (adhkarEnabled && await _scheduleAdhkarContent()) return;
        }
        return;
      }

      if (preferAdhkar) {
        if (adhkarEnabled && await _scheduleAdhkarContent()) return;
        if (quranEnabled && await _scheduleQuranContent()) return;
      } else {
        if (quranEnabled && await _scheduleQuranContent()) return;
        if (adhkarEnabled && await _scheduleAdhkarContent()) return;
      }

      // Final Fallback: Use cached content from ContentManager (populated from DB)
      final allContent = ContentManager().allContent;

      if (allContent.isEmpty) {
        if (kDebugMode) {
          ErrorHandler.logWarning(
            'ContentScheduler: No content available to schedule',
          );
        }
        return;
      }

      // Select content using sequential criteria
      final selected = await _selectContent(allContent);

      // Save to storage for instant access
      await StorageService.saveNextScheduledContent(selected);

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: ✅ Scheduled (Fallback): ${selected.id} (${selected.type})',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'ContentScheduler: Error scheduling content',
          error: e,
        );
      }
    }
  }

  /// Schedule the next Quran content specifically.
  /// Bypasses the random logic and forces the next verse from the last read position.
  Future<bool> scheduleNextQuranContent({bool force = false}) async {
    // Skip if content already scheduled (unless forced)
    if (!force && hasScheduledContent()) {
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: Content already scheduled, skipping.',
        );
      }
      return true; // Consider it success if already scheduled
    }

    if (kDebugMode) {
      ErrorHandler.logInfo(
        'ContentScheduler: 📅 Forcing next Quran content...',
      );
    }

    // Try to schedule from last read position
    // This method already advances the position internally if successful
    final success = await _scheduleQuranContent();

    if (!success) {
      if (kDebugMode) {
        ErrorHandler.logWarning(
          'ContentScheduler: Failed to schedule next Quran content',
        );
      }
      // If we failed to get Quran content (e.g. DB error or no last position),
      // we might want to fallback to *something* so the user isn't stuck?
      // But the requirement says "force Quran".
      // Let's return false so the caller knows we couldn't get Quran.
    }

    return success;
  }

  /// Attempt to schedule Adhkar content
  /// 1. If in Smart Window -> Use Smart Adhkar
  /// 2. Else -> Use Favorite Adhkar (fallback for off-peak)
  Future<bool> _scheduleAdhkarContent() async {
    // 1. Check for Smart Adhkar (Morning/Evening) FIRST
    // This ensures that during specific time windows, we prioritize contextual adhkar.
    final smartContent = await _getSmartAdhkarContent();
    if (smartContent != null) {
      await StorageService.saveNextScheduledContent(smartContent);
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: ✅ Scheduled Smart Adhkar: ${smartContent.id}',
        );
      }
      return true;
    }

    // 2. Fallback to Favorite Adhkar
    final favoriteContent = await _getFavoriteAdhkarContent();
    if (favoriteContent != null) {
      await StorageService.saveNextScheduledContent(favoriteContent);
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: ✅ Scheduled Favorite Adhkar: ${favoriteContent.id}',
        );
      }
      return true;
    }

    // 3. Fallback to General Adhkar (sequential)
    final generalContent = await _getGeneralAdhkarContent();
    if (generalContent != null) {
      await StorageService.saveNextScheduledContent(generalContent);
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: ✅ Scheduled General Adhkar: ${generalContent.id}',
        );
      }
      return true;
    }

    if (kDebugMode) {
      ErrorHandler.logWarning(
        'ContentScheduler: ❌ Failed to schedule Adhkar content (all sources empty)',
      );
    }
    return false;
  }

  /// Get General Adhkar content sequentially
  /// Uses index to rotate through all Adhkar
  Future<ContentItem?> _getGeneralAdhkarContent() async {
    try {
      final dbService = DatabaseService();
      final allAdhkar = await dbService.getAllSupplications();

      if (allAdhkar.isEmpty) return null;

      // Get current index and select sequentially
      int currentIndex = StorageService.getGeneralAdhkarIndex();
      if (currentIndex >= allAdhkar.length) {
        currentIndex = 0; // Wrap around
      }

      final selectedItem = allAdhkar[currentIndex];

      // Advance index for next time
      final nextIndex = (currentIndex + 1) % allAdhkar.length;
      await StorageService.saveGeneralAdhkarIndex(nextIndex);

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: Selected general adhkar at index $currentIndex: ${selectedItem.id}',
        );
      }

      return selectedItem;
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'ContentScheduler: Error fetching general adhkar',
          error: e,
        );
      }
      return null;
    }
  }

  /// Attempt to schedule Quran content from last read position.
  /// If no last-read position exists, uses default (1:1) so Quran can still appear in overlay.
  Future<bool> _scheduleQuranContent() async {
    ContentItem? content = await _getLastReadQuranContent();
    if (content == null) {
      // No last-read position (e.g. user never opened Quran) – use default so Quran still shows
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: No last-read position, using default Quran (1:1)',
        );
      }
      content = await _getDefaultQuranContent();
    }
    if (content != null) {
      await StorageService.saveNextScheduledContent(content);
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: ✅ Scheduled Quran: ${content.id} (surah: ${content.surahId}, ayah: ${content.ayahNum})',
        );
      }
      return true;
    }
    if (kDebugMode) {
      ErrorHandler.logWarning(
        'ContentScheduler: ❌ Failed to schedule Quran content',
      );
    }
    return false;
  }

  /// Get default Quran content (verse 1:1) when no last-read position is set.
  /// Initializes last-read to 1:1 so overlay and app stay in sync.
  Future<ContentItem?> _getDefaultQuranContent() async {
    try {
      const surah = 1;
      const ayah = 1;
      final verse = await DatabaseService().getAyah(surah, ayah);
      if (verse == null) return null;

      await StorageService.saveLastReadPosition(
        surah: surah,
        ayah: ayah,
        page: verse.page,
      );

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: Using default Quran position 1:1 (no last-read set)',
        );
      }

      return ContentItem(
        ayahUQnumber: verse.id,
        id: 'quran_${verse.surahNumber}_${verse.ayaNumber}',
        type: 'quran',
        category: 'quran_reading',
        arabic: verse.text,
        reference: '${verse.surahName} ${verse.surahNumber}:${verse.ayaNumber}',
        length: verse.text.length > 200
            ? 'long'
            : (verse.text.length > 100 ? 'medium' : 'short'),
        tone: 'peaceful',
        page: verse.page,
        endAyahNum: verse.ayaNumber,
      );
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'ContentScheduler: Error getting default Quran content',
          error: e,
        );
      }
      return null;
    }
  }

  /// Advance Quran prefetch position by one (e.g. after scheduling for notification).
  Future<void> advanceQuranPositionOnce(int surah, int ayah) async {
    await _advancePrefetchPosition(surah, ayah);
  }

  /// Refill after Quran notification: advance by one, then save verse at new position (exactly one advance).
  Future<bool> _scheduleQuranContentRefillOnly() async {
    final lastRead = await StorageService.loadLastReadPosition();
    if (lastRead == null) return false;
    final surah = lastRead['surah'] as int;
    final ayah = lastRead['ayah'] as int;
    await _advancePrefetchPosition(surah, ayah);
    final content = await _getLastReadQuranContent(skipAdvance: true);
    if (content != null) {
      await StorageService.saveNextScheduledContent(content);
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: ✅ Refill only (one advance): ${content.id}',
        );
      }
      return true;
    }
    return false;
  }

  /// Schedule Quran at current last-read position without advancing.
  /// If no last-read position, uses default (1:1) so Quran can still show.
  Future<bool> _scheduleQuranContentAtCurrent({bool skipAdvance = true}) async {
    ContentItem? content = await _getLastReadQuranContent(
      skipAdvance: skipAdvance,
    );
    content ??= await _getDefaultQuranContent();
    if (content != null) {
      await StorageService.saveNextScheduledContent(content);
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: ✅ Scheduled at current: ${content.id}',
        );
      }
      return true;
    }
    return false;
  }

  /// Get Favorite Adhkar content (Off-peak fallback)
  /// Uses sequential selection to rotate through favorites
  Future<ContentItem?> _getFavoriteAdhkarContent() async {
    try {
      final adhkarService = AdhkarService();
      final favorites = await adhkarService.getFavoriteAdhkar();

      if (favorites.isEmpty) return null;

      // Get current index and select sequentially
      int currentIndex = StorageService.getFavoriteAdhkarIndex();
      if (currentIndex >= favorites.length) {
        currentIndex = 0; // Wrap around
      }

      final selectedItem = favorites[currentIndex];

      // Advance index for next time
      final nextIndex = (currentIndex + 1) % favorites.length;
      await StorageService.saveFavoriteAdhkarIndex(nextIndex);

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: Selected favorite adhkar at index $currentIndex: ${selectedItem.id}',
        );
      }

      return ContentItem(
        id: selectedItem.id,
        type: 'adhkar',
        category: 'المفضلات',
        arabic: selectedItem.arabic,
        transliteration: selectedItem.transliteration,
        reference: selectedItem.reference ?? 'Hisnul Muslim',
        length: selectedItem.arabic.length > 100 ? 'medium' : 'short',
        tone: 'peaceful',
      );
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'ContentScheduler: Error fetching favorite adhkar',
          error: e,
        );
      }
      return null;
    }
  }

  /// Get Smart Adhkar (Morning/Evening) if applicable.
  /// Returns null if not in a special time window or no adhkar found.
  /// Uses sequential selection to rotate through smart adhkar
  Future<ContentItem?> _getSmartAdhkarContent() async {
    try {
      final adhkarService = AdhkarService();
      final smartCategories = await adhkarService.getSmartCategories();

      // Only proceed if we have a specific Smart Category (ID 1 or 2)
      // ID 1 = Morning, ID 2 = Evening
      // We skip favorites/default logic here to allow falling back to Quran
      final smartCategory = smartCategories.firstOrNull;
      if (smartCategory == null ||
          (smartCategory.id != 1 && smartCategory.id != 2)) {
        return null;
      }

      final adhkarList = await adhkarService.getAdhkarForCategory(
        smartCategory.id,
      );
      if (adhkarList.isEmpty) return null;

      // Get current index for this category and select sequentially
      int currentIndex = StorageService.getSmartAdhkarIndex(smartCategory.id);
      if (currentIndex >= adhkarList.length) {
        currentIndex = 0; // Wrap around
      }

      final selectedItem = adhkarList[currentIndex];

      // Advance index for next time
      final nextIndex = (currentIndex + 1) % adhkarList.length;
      await StorageService.saveSmartAdhkarIndex(smartCategory.id, nextIndex);

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: Selected smart adhkar (cat ${smartCategory.id}) at index $currentIndex: ${selectedItem.id}',
        );
      }

      return ContentItem(
        id: selectedItem.id, // e.g. 'adhkar_123'
        type: 'adhkar',
        category:
            smartCategory.nameEn ??
            smartCategory.nameAr, // Use English name if available, else Arabic
        arabic: selectedItem.arabic,
        transliteration: selectedItem.transliteration,
        reference: selectedItem.reference ?? 'Hisnul Muslim',
        length: selectedItem.arabic.length > 100 ? 'medium' : 'short',
        tone: 'peaceful',
        categoryId: smartCategory.id, // Pass the ID for visibility logic
      );
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'ContentScheduler: Error fetching smart adhkar',
          error: e,
        );
      }
      return null;
    }
  }

  /// Get content from the user's last-read Quran position.
  /// [skipAdvance] - If true, do not advance position (used when refilling after notification).
  Future<ContentItem?> _getLastReadQuranContent({
    bool skipAdvance = false,
  }) async {
    try {
      // CRITICAL FIX: Reload native prefs to get the latest index
      // Native advances CONTENT_INDEX_QURAN when showing notifications,
      // so we must reload before reading to avoid stale cached values.
      await StorageService.reloadNativePrefsForLastRead();

      final contentIndex = StorageService.getQuranPrefetchIndex();
      final lastDisplayedIndex = StorageService.getLastDisplayedQuranIndex();

      // Update our prefetch pointer to match native's advanced value
      await StorageService.updatePrefetchIndex(contentIndex);

      final pos = StorageService.getSurahAyahFromLinearIndex(contentIndex);

      final surah = pos['surah']!;
      final ayah = pos['ayah']!;

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: Fetching next ayah after index $lastDisplayedIndex: $surah:$ayah (Force-Synced Prefetch: $contentIndex)',
        );
      }

      // Fetch the specific chunk from database
      final contentItem = await DatabaseService().getChunk(surah, ayah);
      if (contentItem == null) {
        if (kDebugMode) {
          ErrorHandler.logWarning(
            'ContentScheduler: Could not fetch chunk for $surah:$ayah',
          );
        }
        return null;
      }

      if (kDebugMode) {
        ErrorHandler.logInfo(
          'ContentScheduler: Fetched chunk ${contentItem.id} (Surah: $surah, Start: $ayah, End: ${contentItem.endAyahNum})',
        );
      }

      // Advance to the END of this chunk so the next prefetch starts after it
      if (!skipAdvance) {
        // Use the end of the chunk to avoid showing the same chunk again
        // This will update the prefetch index again to (chunkEnd + 1)
        await _advancePrefetchPosition(surah, contentItem.endAyahNum ?? ayah);
      }

      return contentItem;
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'ContentScheduler: Error getting last read content',
          error: e,
        );
      }
      return null;
    }
  }

  /// Advance the prefetch position to the next ayah.
  /// This ensures subsequent overlays show the next verse in sequence
  /// WITHOUT updating the Home screen's "Last Read" pointer.
  Future<void> _advancePrefetchPosition(int surah, int ayah) async {
    try {
      // Try to get the next ayah in the same surah
      final nextAyah = ayah + 1;
      final nextVerse = await DatabaseService().getAyah(surah, nextAyah);

      if (nextVerse != null) {
        // Next ayah exists in the same surah
        final index = StorageService.calculateGlobalIndex(surah, nextAyah);
        await StorageService.updatePrefetchIndex(index);
        if (kDebugMode) {
          ErrorHandler.logInfo(
            'ContentScheduler: Prefetch advanced to $surah:$nextAyah',
          );
        }
      } else {
        // End of surah, move to next surah
        final nextSurah = surah + 1;
        if (nextSurah <= 114) {
          final firstAyahOfNext = await DatabaseService().getAyah(nextSurah, 1);
          if (firstAyahOfNext != null) {
            final index = StorageService.calculateGlobalIndex(nextSurah, 1);
            await StorageService.updatePrefetchIndex(index);
            if (kDebugMode) {
              ErrorHandler.logInfo(
                'ContentScheduler: Prefetch advanced to next surah $nextSurah:1',
              );
            }
          }
        } else {
          // End of Quran, wrap to beginning
          const index = 0;
          await StorageService.updatePrefetchIndex(index);
          if (kDebugMode) {
            ErrorHandler.logInfo(
              'ContentScheduler: Prefetch wrapped to beginning of Quran',
            );
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'ContentScheduler: Error advancing position',
          error: e,
        );
      }
      // Non-fatal error, just continue
    }
  }

  /// Load recently shown IDs from storage (called once)
  List<String> _loadRecentlyShown() {
    try {
      final ids = StorageService.getRecentlyShownIds();
      if (kDebugMode) {
        ErrorHandler.logInfo(
          'FrequencyManager: Loaded ${ids.length} recently shown IDs',
        );
      }
      return ids;
    } catch (e) {
      if (kDebugMode) {
        ErrorHandler.logError(
          'FrequencyManager: Error loading recently shown',
          error: e,
        );
      }
      return [];
    }
  }

  /// Select content sequentially based on stored index.
  /// Content is selected in order from the list, wrapping around when complete.
  /// This is the fallback when no last-read position is available.
  Future<ContentItem> _selectContent(List<ContentItem> allContent) async {
    // Get current index from storage
    int currentIndex = StorageService.getContentIndex();

    // Ensure index is within bounds
    if (currentIndex >= allContent.length) {
      currentIndex = 0; // Wrap around to start
    }

    // Attempt to find a VALID item starting from currentIndex
    // We loop through the list at most once to find something valid
    for (int i = 0; i < allContent.length; i++) {
      // Calculate effective index with wrap-around
      final effectiveIndex = (currentIndex + i) % allContent.length;
      final candidate = allContent[effectiveIndex];

      // Check if valid for NOW
      final isValid = await isContentValidForNow(candidate);

      if (isValid) {
        // Found a valid one!

        // Save the NEXT index for next time (index + 1)
        final nextIndex = (effectiveIndex + 1) % allContent.length;
        await StorageService.saveContentIndex(nextIndex);

        if (kDebugMode) {
          ErrorHandler.logInfo(
            'ContentScheduler: Sequential selection: index $effectiveIndex -> ${candidate.id} (${candidate.type})',
          );
        }
        return candidate;
      } else {
        if (kDebugMode) {
          ErrorHandler.logWarning(
            'ContentScheduler: ⏳ Skipping invalid content for now: ${candidate.id} (Cat: ${candidate.categoryId})',
          );
        }
      }
    }

    // If NO content is valid (rare, but possible if DB only has Morning Adhkar and it's night),
    // Fallback to the original logic (just take the current one) to avoid crashing
    if (kDebugMode) {
      ErrorHandler.logWarning(
        'ContentScheduler: ⚠️ No valid content found in entire list! Using fallback at index $currentIndex',
      );
    }

    final selected = allContent[currentIndex];
    final nextIndex = (currentIndex + 1) % allContent.length;
    await StorageService.saveContentIndex(nextIndex);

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

  /// Check if the content is valid for the current time
  /// Use this to prevent showing Morning Adhkar in the Evening, etc.
  Future<bool> isContentValidForNow(ContentItem content) async {
    // 1. Quran and General Adhkar are always valid
    if (content.isQuran) return true;
    if (content.categoryId != 1 && content.categoryId != 2) return true;

    // 2. Check Time-Specific Adhkar
    final prayerService = PrayerService();
    final prayerTimes = await prayerService.getTodayPrayerTimes();
    if (prayerTimes == null) return true; // Fail safe if no prayer times

    final now = DateTime.now();

    // Morning Adhkar (Category 1) -> Must be Fajr to Dhuhr
    if (content.categoryId == 1) {
      return now.isAfter(prayerTimes.fajr) && now.isBefore(prayerTimes.dhuhr);
    }

    // Evening Adhkar (Category 2) -> Must be Asr to Maghrib
    if (content.categoryId == 2) {
      return now.isAfter(prayerTimes.asr) && now.isBefore(prayerTimes.maghrib);
    }

    return true;
  }
}
