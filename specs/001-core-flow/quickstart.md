# Quickstart: Core Flows (001-core-flow)

**Branch**: `001-core-flow` | **Date**: 2025-02-14

## Prerequisites

- Flutter SDK 3.10+
- Dart 3.10+
- Android SDK 21+
- Xcode 15+ (iOS)
- Kotlin 1.x, Swift 5.x
- Riverpod, get_it, injectable (see plan.md)

## Setup

```bash
# Clone and enter repo
cd hisn

# Install dependencies
flutter pub get

# Run DI code generation (get_it + injectable)
dart run build_runner build --delete-conflicting-outputs

# Run on Android
flutter run

# Run on iOS
flutter run -d ios
```

## Key Paths

| Purpose | Path |
|---------|------|
| Feature spec | `specs/001-core-flow/spec.md` |
| Plan | `specs/001-core-flow/plan.md` |
| Data model | `specs/001-core-flow/data-model.md` |
| Contracts | `specs/001-core-flow/contracts/` |
| Quran reader | `packages/quran_library` |
| Content scheduling | `lib/services/content_scheduler.dart` |
| Storage (SharedPreferences) | `lib/services/storage_service.dart` |
| DI config | `lib/injection.dart` |
| Riverpod providers | `lib/providers/` |
| Native overlay (Android) | `android/.../ContentManager.kt`, `OverlayService.kt` |
| Native notifications (iOS) | `ios/Runner/NotificationManager.swift` |

## Progress Keys (SharedPreferences)

| Key | Description |
|-----|-------------|
| `flutter.quran_last_displayed_index` | Last verse in displayed chunk (0–6235) |
| `flutter.quran_content_index` | Next verse to display (prefetch) |
| `flutter.scheduled_content` | JSON ContentItem for next overlay/notification |

## Flow Summary

1. **Home** → Reads `quran_last_displayed_index` → Fetches chunk → "Continue Reading"
2. **Reader** → On exit: writes `last_displayed_index`, `prefetch_index`
3. **Overlay (Android)** → Reads `scheduled_content` → Shows chunk → Writes `last_displayed_index`, advances prefetch
4. **Notification (iOS)** → Same as overlay
5. **ContentScheduler** → Reads prefetch → Fetches chunk → Writes `scheduled_content` → Advances prefetch

## Tests

```bash
flutter test
# Integration: test/integration/overlay_navigation_test.dart
# Services: test/services/content_scheduler_test.dart
```
