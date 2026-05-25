# Research: In-App Store Review Prompt

**Feature**: 008-app-review-popup  
**Date**: 2025-02-21

## 1. Package for opening the store (review page)

**Decision**: Use `in_app_review` (pub.dev package).

**Rationale**:
- Provides `openStoreListing(appStoreId: '...')` which opens the App Store review screen on iOS and Play Store on Android. Not quota-limited (unlike `requestReview()`), so it fits a custom dialog that opens the store on tap.
- Single package for both platforms; well-maintained, supports Android/iOS/macOS.
- When user taps "Review" in our dialog, we call `openStoreListing()`; if it fails (e.g. no store, no network), we treat as dismissed per FR-011.

**Alternatives considered**:
- `store_redirect`: Simpler redirect API; we chose `in_app_review` for consistency and optional future use of `requestReview()` if product changes.
- `url_launcher` + manual store URLs: More boilerplate and platform branching; `in_app_review` abstracts that.

---

## 2. Where to increment "main app open" count

**Decision**: Increment in the main-app entry path only: (a) once on cold start when `main()` runs the non-overlay branch (after `StorageService.init()`), and (b) once per resume when the main app returns to foreground (using `WidgetsBindingObserver` in the root that owns the main app, e.g. `HesnAppLoader` or the widget that builds `HomeScreen`).

**Rationale**:
- Overlay launches already run `OverlayApp` in `main()`; we never run `HesnAppLoader` there, so we do not increment in overlay path (FR-010).
- Cold start: we only enter the branch that calls `StorageService.init()` and `runApp(HesnAppLoader())`, so one increment there is correct.
- Resume: the main app is already mounted; we need a single place that sees "app resumed" and increments. Using `WidgetsBindingObserver.didChangeAppLifecycleState` in the root of the main app ensures we count each transition to resumed/active once per session.

**Alternatives considered**:
- Incrementing only in `main()`: Would miss resume-from-background; rejected.
- Incrementing in `HomeScreen` only: Would miss if user is on another tab/screen when resuming; acceptable if we define "open" as "home (or main shell) became visible" — but spec says "main-app open" meaning each time the main app is brought to foreground, so root-level lifecycle is the right place.

---

## 3. Where to show the review dialog and when (delay)

**Decision**: Show the dialog from the root of the main app UI (e.g. from the widget that builds the home/main shell), after the first frame of the main screen is visible, with a short delay (1–2 seconds). Use a post-frame callback plus `Future.delayed` so the user sees the app first (FR-008).

**Rationale**:
- Spec requires the prompt after the main screen (e.g. home) is visible with an optional short delay.
- Implementing as: when the main app root (or home) has built and is visible, check eligibility; if eligible, wait 1–2 seconds then show the dialog. This avoids showing before layout and matches FR-008.

**Alternatives considered**:
- Showing from `main()` after `runApp`: Too early; user would not see the main screen first.
- Showing only from `HomeScreen`: Acceptable and likely implementation; the "root" that owns home is the natural place so the dialog overlays the main content.

---

## 4. Detecting "store failed to open" (FR-011)

**Decision**: Call `in_app_review`’s `openStoreListing()` and catch errors (e.g. `PlatformException` or timeout). On any failure or when we cannot confirm the store opened, treat as dismissed: do not set state to "accepted"; next prompt in 4 main-app opens.

**Rationale**:
- FR-011 requires treating tap-on-Review-but-store-failed as dismissed.
- The plugin may throw on network/store unavailable; we do not need to detect "user returned without reviewing" — only "we could not open the store" to classify as failure.

**Alternatives considered**:
- Treating only specific error codes: We use a broad catch so any failure is treated as dismissed; avoids platform-specific error handling.
