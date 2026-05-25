# Project Structure Analysis: Hesn

**Date**: 2025-02-14  
**Purpose**: Document directory layout, file counts, and key modules for project analysis

## Directory Structure

### Root Level Directories

- `lib/` - Main Dart/Flutter application code
- `android/` - Android platform-specific code (Kotlin)
- `ios/` - iOS platform-specific code (Swift)
- `packages/` - Local packages (quran_library, device_apps)
- `assets/` - Static assets (images, content databases)
- `specs/` - Feature specifications and documentation
- `tools/` - Utility scripts
- `test/` - Test files (if present)

### Key Modules

#### lib/ Structure
- `lib/main.dart` - Application entry point
- `lib/models/` - Data models
- `lib/services/` - Business logic services
- `lib/screens/` - UI screens
- `lib/utils/` - Utility functions and constants
- `lib/l10n/` - Localization files

#### Platform-Specific Code
- `android/app/src/main/kotlin/com/ahmed/hisn/` - Android native code
- `ios/` - iOS native code and configuration

#### Packages
- `packages/quran_library/` - Quran content library
- `packages/device_apps/` - Device app detection (Android)

## File Counts

- **Dart files**: [Count from dart-file-count.txt]
- **Kotlin files**: Android platform code
- **Swift files**: iOS platform code

## Key Dependencies

From `pubspec.yaml`:
- **State Management**: flutter_riverpod, riverpod_annotation
- **Dependency Injection**: get_it, injectable
- **Storage**: shared_preferences, sqflite
- **Firebase**: firebase_core, firebase_messaging
- **Location**: geolocator, flutter_compass
- **Prayer Times**: adhan
- **Localization**: flutter_localizations, intl

## Architecture Patterns

- **State Management**: Riverpod (replacing GetX)
- **Dependency Injection**: get_it + injectable
- **Platform Channels**: For Android-specific features (app detection, overlay)
- **Local Storage**: SharedPreferences for settings, sqflite for Quran content

## Notes

- Project follows Flutter best practices with clear separation of concerns
- Platform-specific code isolated in android/ and ios/ directories
- Local packages used for reusable components (quran_library, device_apps)
- Firebase integration for messaging/notifications
