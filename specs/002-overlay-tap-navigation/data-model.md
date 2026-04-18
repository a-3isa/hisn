# Data Model: Overlay and Notification Tap-to-Content Navigation

**Branch**: `002-overlay-tap-navigation` | **Date**: 2025-02-14

## Overview

No new entities. Reuses ContentItem, QuranProgress, and ScheduledContent from 001-core-flow. Defines the **NavigationArgs** payload passed from overlay/notification tap to Flutter for navigation.

---

## NavigationArgs (Tap Event Payload)

Payload passed from native (Android OverlayService, Android notification Intent, iOS notification userInfo) to Flutter `OverlayNavigationHandler.handleNavigation`.

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| contentType | string | yes | `quran` \| `supplication` \| `adhkar` \| `hisn` |
| surahId | int | yes (Quran) | Surah number 1–114 |
| ayahNum | int | yes (Quran) | Verse number (or endAyahNum for chunk) |
| adhkarId | int | yes (Adhkar) | Specific Adhkar item ID for detail screen |
| categoryName | string | yes (Adhkar) | Adhkar category name for lookup |

**Validation**:
- Quran: surahId and ayahNum must be present and valid
- Adhkar: adhkarId and/or categoryName for AdhkarDetailScreen navigation

**Source**:
- Android overlay tap: OverlayService passes via Intent extras (action `navigateToContent`)
- Android notification tap: HesnMonitorService must put extras in openIntent
- iOS notification tap: NotificationManager passes userInfo to Flutter channel

---

## Reused Entities (001-core-flow)

- **ContentItem**: Schema unchanged; used for overlay/notification display and navigation payload derivation
- **ContentWithMetadata** (Android): Used by OverlayService; has surahId, ayahNum, adhkarId, categoryName
- **ScheduledContent**: Same keys; no changes

---

## State Transitions

1. **Overlay content tap** → Native/Flutter invokes navigation with NavigationArgs → OverlayNavigationHandler routes to Quran reader or Adhkar detail
2. **Notification tap** → System delivers Intent/userInfo → MainActivity/AppDelegate passes to Flutter → OverlayNavigationHandler routes
3. **Invalid content** → OverlayNavigationHandler catches error → Navigate to home screen (no crash)
