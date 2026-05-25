---
id: "cec24f36-0d1d-4651-b577-98743219a4c4"
title: "Core Flows: Unified Quran Progress & Feature Integration"
createdAt: "1770996736121"
updatedAt: "1770996823389"
type: spec
---

# Core Flows: Unified Quran Progress & Feature Integration

## Overview

This spec defines the user flows for the refactored Hisn app, focusing on how Quran reading progress integrates seamlessly across the home screen, intervention overlays, content notifications, and Quran reader. All flows share a single source of truth for reading progress, ensuring users see consistent positions regardless of entry point.

**Core Principle:** Quran progress advances in **chunks** (multi-verse segments), not single verses. All touchpoints display and track the same position.

---

## Flow 1: Home Screen - Continue Reading

**Description:** User views and resumes Quran reading from the home screen.

**Trigger:** App launch or return to home screen

**Steps:**

1. User opens app or returns to home screen
2. Home screen loads and displays "Continue Reading" card
3. Card shows:
   - Last read chunk reference (e.g., "Al-Baqarah 10-12")
   - Preview of the last verse in that chunk
   - Arabic verse number decoration
4. User taps "Continue Reading" card
5. App navigates to Quran reader
6. Reader opens at the exact page containing the displayed verse
7. Reader scrolls to highlight the specific verse shown on the card
8. User reads, scrolls, or navigates to other verses
9. User returns to home screen (back button or gesture)
10. Home screen immediately refreshes "Continue Reading" card
11. Card now shows the current page/verse position from the reader

**Exit:** User remains on home screen or navigates to other features

---

## Flow 2: Intervention Overlay - Blocked App Trigger

**Description:** User attempts to open a blocked app and sees intervention overlay with Quran/Adhkar content.

**Trigger:** User taps a blocked app icon (Android only)

**Steps:**

1. User taps blocked app icon
2. System detects blocked app and checks frequency limits
3. If frequency allows, overlay appears with glassmorphic UI
4. Overlay displays pre-scheduled content:
   - **For Quran:** Shows next chunk in reading sequence (e.g., verses 2:13-15)
   - **For Adhkar:** Shows time-appropriate dhikr (morning/evening) or favorite
5. Content displays:
   - Arabic text (full chunk for Quran)
   - Transliteration (if available)
   - Reference (e.g., "Al-Baqarah 13-15")
   - Icon indicating content type
6. User has two options:
   - **Option A:** Tap "Continue to App" button
   - **Option B:** Tap "Go to Source" button (if content is time-appropriate)

**Option A - Continue to App:**
7a. User taps "Continue to App"
8a. System records that chunk was displayed
9a. System advances progress to next chunk (e.g., 2:16-18)
10a. Overlay closes with reverse animation
11a. Blocked app opens normally
12a. Background: Next content is pre-scheduled for future overlays

**Option B - Go to Source:**
7b. User taps "Go to Source"
8b. System records that chunk was displayed
9b. System advances progress to next chunk
10b. Overlay closes
11b. Main app opens to home screen
12b. App immediately navigates to Quran reader at the displayed chunk
13b. Reader highlights the chunk that was shown in overlay

**Exit:** User is either in blocked app (Option A) or reading Quran/Adhkar in main app (Option B)

**Note:** "Go to Source" button only appears for:

- Quran content (always)
- Morning Adhkar (only between Fajr and Dhuhr)
- Evening Adhkar (only between Asr and Maghrib)

---

## Flow 3: Content Notification - iOS Background Reminder

**Description:** User receives periodic content notification while app is backgrounded (iOS only).

**Trigger:** Time-based interval (user-configured) while app is in background

**Constraints:**

- A new notification **must not** be triggered if a previous content notification is still showing (not yet dismissed or tapped). The system schedules the next notification only after the current one has been acted upon.

**Steps:**

1. App is backgrounded on iOS device
2. System checks notification interval and eligibility (including: no content notification currently showing)
3. If eligible, system retrieves next scheduled content chunk and records it as "displayed" (advance happens at schedule time)
4. Notification appears with:
   - Title: "القرآن الكريم" or "حِصْن المُسلم"
   - Body: Arabic text of the chunk + reference
5. User has two options:
   - **Option A:** Dismiss notification
   - **Option B:** Tap notification

**Option A - Dismiss:**
6a. User swipes away notification
7a. Chunk was already recorded as displayed when the notification was prepared (iOS does not provide a callback for swipe-dismiss)
8a. System may now schedule the next notification (previous one no longer showing)

**Option B - Tap Notification:**
6b. User taps notification
7b. System records chunk as displayed (if not already at schedule time) and advances progress
8b. App opens to home screen
9b. App immediately navigates to the content source:
   - For Quran: Opens reader at the chunk shown in notification
   - For Adhkar: Opens adhkar detail screen for that category
10b. Content is highlighted/scrolled into view

**Exit:** User is either still in other app (Option A) or reading content in Hisn app (Option B)

---

## Flow 4: Quran Reader - Manual Reading & Bookmarking

**Description:** User browses and reads Quran, optionally bookmarking positions.

**Trigger:** User navigates to Quran from home screen quick actions or surah list

**Steps:**

1. User taps "Quran" quick action or navigates from menu
2. Surah list screen appears showing all 114 surahs
3. User scrolls and taps a surah
4. Quran reader opens at the first page of that surah
5. User reads, scrolls through pages
6. User can:
   - Swipe left/right to change pages
   - Tap verse to see options (bookmark, tafsir, etc.)
   - Use page jump controls
7. **Implicit Progress Update:** As user navigates, current page/verse is tracked
8. **Explicit Bookmark (Optional):**
   - User long-presses a verse
   - Bookmark menu appears
   - User taps "Bookmark" or "Set as Last Read"
   - System updates progress to that specific verse
9. User exits reader (back button)
10. System saves current position as last read
11. Home screen "Continue Reading" card updates immediately

**Exit:** User returns to home screen or surah list

**Progress Update Rules:**

- Navigating to a new page updates internal position (not committed)
- Exiting reader commits the current page as last read
- Explicit bookmark immediately commits that verse as last read
- Progress is saved as the **start of the current chunk** containing the verse

---

## Flow 5: Quran Progress Synchronization (Background)

**Description:** System maintains unified progress across all features.

**Trigger:** Any action that displays or navigates to Quran content

**Steps:**

1. **Content Display Event** occurs:
   - Overlay shows Quran chunk
   - Notification displays Quran chunk
   - User navigates in Quran reader
   - User bookmarks a verse
2. System identifies the chunk boundaries (start verse, end verse)
3. System calculates global linear index for the chunk end
4. System updates unified progress state:
   - `last_displayed_index`: Index of last verse in displayed chunk
   - `prefetch_index`: Index of first verse in next chunk
5. System persists to storage (single source of truth)
6. System pre-schedules next content chunk for future display
7. All UI components observing progress receive update:
   - Home screen "Continue Reading" card
   - Overlay content scheduler
   - Notification content scheduler
8. UI updates silently (no toast or animation)

**Exit:** Progress is synchronized, all features show consistent position

**Synchronization Guarantees:**

- Home screen always shows the last displayed chunk
- Next overlay always shows the chunk after last displayed
- Next notification always shows the chunk after last displayed
- No drift between platforms or features

---

## Flow 6: App Monitoring & Service Lifecycle

**Description:** Background services monitor app usage and maintain reliability.

**Trigger:** App launch, device boot, or service restart

**Steps:**

1. App launches or device boots
2. Service coordinator initializes all background services:
   - App monitor service (for blocked app detection)
   - Prayer scheduler service (for prayer time notifications)
   - Content scheduler service (for pre-scheduling content)
3. Services register with system for lifecycle management
4. App monitor begins polling for foreground app (Android)
5. When blocked app detected:
   - Check frequency limits
   - Retrieve pre-scheduled content
   - Trigger overlay display (Flow 2)
6. Services communicate via event bus (not shared state)
7. If service stops unexpectedly:
   - System detects via heartbeat mechanism
   - Service coordinator restarts failed service
   - Services resume from last known state
8. On low memory or battery optimization:
   - Services gracefully reduce resource usage
   - Critical functions (prayer times) remain active
   - Non-critical functions (content pre-scheduling) pause

**Exit:** Services run reliably in background until app is force-stopped

---

## Flow 7: Settings & Preferences

**Description:** User configures app behavior and content preferences.

**Trigger:** User taps Settings icon from home screen

**Steps:**

1. User taps Settings icon
2. Settings screen appears with sections:
   - **Content Preferences:** Enable/disable Quran, Adhkar
   - **Intervention Settings:** Frequency interval, blocked apps
   - **Notification Settings:** iOS notification interval
   - **Prayer Times:** Location, calculation method
   - **App Settings:** Language, theme, permissions
3. User modifies settings
4. Changes are saved immediately
5. System propagates changes to affected services:
   - Content scheduler updates content mix
   - Frequency manager updates interval
   - Prayer service recalculates times
6. User exits settings
7. Home screen reflects any relevant changes

**Exit:** User returns to home screen with updated preferences

---

## Flow 8: Onboarding & Permissions

**Description:** New user completes setup and grants necessary permissions.

**Trigger:** First app launch

**Steps:**

1. User opens app for first time
2. Onboarding screen appears with:
   - Welcome message
   - Feature overview (Quran, Adhkar, App Monitoring)
   - Permission explanations
3. User swipes through onboarding slides
4. Permission request screen appears
5. User grants permissions one by one:
   - Notification permission (for content reminders)
   - Usage access (for app monitoring - Android)
   - Overlay permission (for intervention overlays - Android)
   - Location permission (for prayer times)
6. For each permission:
   - System explains why it's needed
   - User taps "Grant" or "Skip"
   - System opens system settings if needed
7. User completes onboarding
8. App navigates to home screen
9. Permission status card appears if any permissions missing
10. User can grant missing permissions later from home screen

**Exit:** User is on home screen, ready to use app

---

## Key Integration Points

### Quran Progress State

- **Single Source of Truth:** Unified progress service owns all position data
- **Chunk-Based:** Progress tracks chunks (multi-verse segments), not individual verses
- **Global Index:** Uses 0-based linear index (0-6235) for precise positioning
- **Bidirectional Sync:** Flutter ↔ Native Android via structured events

### Content Scheduling

- **Pre-Scheduling:** Next content is always scheduled before display
- **Smart Selection:** 50/50 mix of Quran (sequential) and Adhkar (time-based)
- **Frequency Management:** Respects user-configured intervals
- **Fallback Handling:** Graceful degradation if content unavailable

### Service Communication

- **Event Bus:** Services publish/subscribe to events (not shared state)
- **Dependency Injection:** Explicit service dependencies
- **Lifecycle Coordination:** Central coordinator manages service lifecycle
- **Error Recovery:** Automatic restart with exponential backoff

### Platform Differences

- **Android:** Intervention overlays when blocked apps opened
- **iOS:** Content notifications at time intervals
- **Shared:** Same Quran progress, same content scheduling logic
- **Native Bridge:** Type-safe communication via structured events

---

## Sequence Diagram: Unified Progress Flow

```mermaid
Note: "ProgressService" in this diagram represents the combined behavior of StorageService + ContentScheduler.
sequenceDiagram
    participant User
    participant HomeScreen
    participant ProgressService
    participant Overlay
    participant Storage
    participant ContentScheduler

    User->>HomeScreen: Opens app
    HomeScreen->>ProgressService: Get last read position
    ProgressService->>Storage: Load last_displayed_index
    Storage-->>ProgressService: Returns index 150
    ProgressService-->>HomeScreen: Chunk 2:10-12
    HomeScreen->>User: Shows "Continue Reading" card

    User->>User: Opens blocked app
    Overlay->>ContentScheduler: Get next content
    ContentScheduler->>ProgressService: Get prefetch_index
    ProgressService->>Storage: Load prefetch_index
    Storage-->>ProgressService: Returns index 153
    ProgressService-->>ContentScheduler: Next chunk 2:13-15
    ContentScheduler-->>Overlay: Content ready
    Overlay->>User: Shows chunk 2:13-15

    User->>Overlay: Dismisses overlay
    Overlay->>ProgressService: Record chunk displayed (2:13-15)
    ProgressService->>ProgressService: Calculate new indices
    ProgressService->>Storage: Update last_displayed=155, prefetch=156
    ProgressService->>ContentScheduler: Schedule next content
    ContentScheduler->>Storage: Save scheduled chunk 2:16-18

    User->>HomeScreen: Returns to app
    HomeScreen->>ProgressService: Get last read position
    ProgressService->>Storage: Load last_displayed_index
    Storage-->>ProgressService: Returns index 155
    ProgressService-->>HomeScreen: Chunk 2:13-15
    HomeScreen->>User: Shows updated "Continue Reading" card
```

---

## Success Metrics

After implementing these flows, success is measured by:

1. **Progress Consistency:** Home screen, overlay, and notifications always show sequential chunks
2. **Zero Drift:** No position mismatches between features
3. **Service Reliability:** Background services run without unexpected stops
4. **User Confidence:** Users trust that their reading progress is preserved
5. **Performance:** Progress updates happen instantly (<100ms)
6. **Platform Parity:** iOS and Android users have equivalent experiences (within platform constraints)
