# hisn Development Guidelines

Auto-generated from all feature plans. Last updated: 2026-04-14

## Active Technologies
- Dart 3.10.4 / Flutter 3.13+ + `firebase_crashlytics` (existing), `firebase_core` (existing) (013-crashlytics-audit)
- N/A (instrumentation only — no schema changes) (013-crashlytics-audit)
- TypeScript (Node 20) for Cloud Functions; Dart/Flutter 3.13+ for mobile + `firebase-admin` v12 (existing), `firebase-functions` v4.5 (existing), `firebase_messaging` Flutter SDK (existing) (014-admin-announcements)
- Firestore — `announcements` collection (new); no schema changes to existing collections (014-admin-announcements)

- Dart ^3.10.4 / Flutter 3.13+ + Flutter (Material) — `DefaultTabController`, `TabBar`, `TabBarView`; `quran_library` (internal package) for `QuranLibrary.allJoz`, `QuranLibrary.allHizb` name lists (012-quran-subtabs-navigation)

## Project Structure

```text
src/
tests/
```

## Commands

# Add commands for Dart ^3.10.4 / Flutter 3.13+

## Code Style

Dart ^3.10.4 / Flutter 3.13+: Follow standard conventions

## Recent Changes
- 014-admin-announcements: Added TypeScript (Node 20) for Cloud Functions; Dart/Flutter 3.13+ for mobile + `firebase-admin` v12 (existing), `firebase-functions` v4.5 (existing), `firebase_messaging` Flutter SDK (existing)
- 013-crashlytics-audit: Added Dart 3.10.4 / Flutter 3.13+ + `firebase_crashlytics` (existing), `firebase_core` (existing)

- 012-quran-subtabs-navigation: Added Dart ^3.10.4 / Flutter 3.13+ + Flutter (Material) — `DefaultTabController`, `TabBar`, `TabBarView`; `quran_library` (internal package) for `QuranLibrary.allJoz`, `QuranLibrary.allHizb` name lists

<!-- MANUAL ADDITIONS START -->
<!-- MANUAL ADDITIONS END -->
