# Research: Overlay and Notification Tap-to-Content Navigation

**Branch**: `002-overlay-tap-navigation` | **Date**: 2025-02-14

## Decision 1: Root Causes of Broken Navigation

**Decision**: Two gaps identified:

1. **Flutter intervention overlay**: Content area (Arabic, reference, transliteration) is not tappable; only "Go to Source" button triggers `_handleNavigateToSource`. Wrap content in `GestureDetector` calling same handler when `content.hasNavigationData`.

2. **Android content notification (HesnMonitorService path)**: `openIntent` for the notification has no extras (surahId, ayahNum, adhkarId, categoryName). MainActivity handles tap and calls `contentNotificationDismissed(null)`. Flutter falls back to `getContentNotificationNavigationArgs()`, which was never set for this path (only for Flutter-scheduled iOS notifications). Fix: put content extras in the Intent.

**Rationale**: Codebase analysis of OverlayService.kt, intervention_overlay_screen.dart, HesnMonitorService.kt, MainActivity.kt, and main.dart.

**Alternatives considered**: Storing nav args in SharedPreferences before showing notification (HesnMonitorService would need to call Flutter/native bridge) — rejected; passing extras in Intent is simpler and self-contained.

---

## Decision 2: Content vs Entire Overlay Tap Target

**Decision**: Only the content/text body (Arabic, reference, transliteration) is tappable. Padding, decorative areas, and buttons retain their own behavior. Native OverlayService already uses `cardContainer.setOnClickListener` — ensure the card covers the content body only, not padding/decorative areas.

**Rationale**: Spec clarification: content body only.

**Alternatives considered**: Entire overlay tappable — rejected per spec.

---

## Decision 3: Adhkar Navigation to Detail Screen

**Decision**: Navigate to `AdhkarDetailScreen(category: category)` for Adhkar items. OverlayNavigationHandler already does this. Ensure `adhkarId` is passed for precise item highlighting if supported; otherwise category suffices for Adhkar detail screen.

**Rationale**: Spec clarification; existing AdhkarDetailScreen shows category content.

**Alternatives considered**: List filtered to category — rejected; detail screen matches spec.

---

## Decision 4: Invalid Content Fallback

**Decision**: Navigate to home screen when tapped content is unavailable. OverlayNavigationHandler should catch failures and pop to home or push HomeScreen. Avoid crash; no SnackBar required per "silent UI" preference from 001-core-flow.

**Rationale**: Spec clarification: home screen only.

**Alternatives considered**: Last valid content — rejected per spec.
