# Hisn (حِصْن) – Your Spiritual Fortress

An Islamic productivity app for Android and iOS. Hisn helps you stay connected to the Quran and adhkar (remembrances) through gentle interventions when you open selected apps, prayer times, and a full reading experience.

## Features

- **Quran** – Read by page (Madani Mushaf), with bookmarks and last-read position
- **Hisnul Muslim (Adhkar)** – Categories, search, and counters for daily remembrances
- **Prayer times & Qibla** – Location-based prayer times and compass
- **Intervention overlay** – When you open a blocked app (e.g. social), a short verse or dhikr is shown; you can dismiss or tap “Keep reading” to open the main app at that content
- **Statistics** – Track interruptions and time spent with content
- **Localization** – Arabic and English

## Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) **3.10.4** or compatible (see `pubspec.yaml` `environment.sdk`)
- Android Studio / Xcode for running on device or simulator

## Setup

1. **Clone and install dependencies**

   ```bash
   git clone <repo-url>
   cd hisn
   flutter pub get
   ```

2. **Assets**  
   The app expects SQLite databases in `assets/content/`:
   - `Quraan.sqlite` – Quran text (and optional tafseer)
   - `hisnul_muslim.sqlite` – Hisnul Muslim adhkar

   Ensure these files are present (or add placeholder/scripts as in your workflow).

3. **Run**

   ```bash
   flutter run
   ```

   For a specific device: `flutter run -d <device_id>` (use `flutter devices` to list).

## Tests

```bash
flutter test
```

To run tests with coverage:

```bash
flutter test --coverage
```

Coverage reports are generated in the `coverage/` directory. Open `coverage/lcov.info` or use tools like `lcov` to view HTML reports.

## Build

- **Android (APK):** `flutter build apk`
- **Android (App Bundle):** `flutter build appbundle`
- **iOS:** `flutter build ios` (then open Xcode for signing/archive)

## Architecture Overview

### State Management
- **Riverpod**: Modern state management solution (replacing GetX)
- Used for reactive state updates across the app
- ProviderScope wraps the app in `main.dart`

### Dependency Injection
- **get_it + injectable**: Dependency injection with code generation
- Configuration in `lib/injection.dart`
- Run `dart run build_runner build --delete-conflicting-outputs` after adding new injectable services

### Service Layer
- **Singleton Pattern**: Services like `PrayerService`, `FirebaseService`, `AnalyticsService` use singleton pattern for consistent access
- **Service Organization**: Services handle business logic, separated from UI and models
- **Platform Channels**: Used for Android-specific features (app detection, overlay, native services)

### Local Storage
- **SharedPreferences**: Primary storage mechanism (Flutter + native bridge)
- **SQLite (sqflite)**: For Quran and Adhkar content databases
- **StorageService**: Centralized storage management with static methods

### Platform-Specific Code
- **Android**: Native Kotlin code in `android/app/src/main/kotlin/` for:
  - App monitoring service
  - Overlay window management
  - Content scheduling
  - Prayer/adhan notifications
- **iOS**: Native Swift code in `ios/` directory

### Local Packages
- **quran_library**: Reusable Quran reading components
- **device_apps**: Custom package for device app detection

## Development Workflow

### Setup
1. Clone the repository
2. Install dependencies: `flutter pub get`
3. Generate dependency injection code: `dart run build_runner build --delete-conflicting-outputs`
4. Ensure SQLite databases are in `assets/content/`:
   - `Quraan.sqlite`
   - `hisnul_muslim.sqlite`

### Running the App
```bash
# Run on connected device/emulator
flutter run

# Run on specific device
flutter run -d <device_id>

# List available devices
flutter devices
```

### Testing
```bash
# Run all tests
flutter test

# Run tests with coverage
flutter test --coverage

# Run specific test file
flutter test test/services/prayer_service_test.dart
```

### Code Quality
```bash
# Run static analysis
flutter analyze

# Fix formatting
flutter format .

# Check for linter issues
flutter analyze
```

### Building
```bash
# Android APK
flutter build apk

# Android App Bundle (for Play Store)
flutter build appbundle

# iOS (then open Xcode for signing/archive)
flutter build ios
```

## Contribution Guidelines

### Code Style
- Follow Flutter/Dart style guidelines
- Use `flutter format .` before committing
- Ensure `flutter analyze` passes with 0 issues
- Prefer `const` constructors where possible
- Use meaningful variable and function names

### Testing Requirements
- **New features MUST include tests**: All new services and screens should have corresponding test files
- **Test Coverage**: Aim for at least 60% coverage for services and critical screens
- **Test Structure**: Mirror `lib/` structure in `test/` directory
  - `test/services/` for service unit tests
  - `test/screens/` for widget tests
  - `test/models/` for model tests
  - `test/integration/` for integration tests

### Pull Request Process
1. Create a feature branch from `main`
2. Make your changes with tests
3. Ensure all tests pass: `flutter test`
4. Ensure static analysis passes: `flutter analyze`
5. Update documentation if needed
6. Submit PR with clear description

### Commit Messages
- Use clear, descriptive commit messages
- Reference issue numbers if applicable
- Format: `[Type] Brief description`

### Code Review
- All PRs require review before merging
- Address review feedback promptly
- Ensure CI checks pass before requesting review

## Project structure

- `lib/` – Flutter app
  - `main.dart` – Entry point, overlay vs main app, navigation from native
  - `screens/` – Home, Quran, Adhkar, Settings, etc.
  - `services/` – Database, storage, content scheduling, app monitoring
  - `models/`, `widgets/`, `data/`, `utils/`, `l10n/`
  - `injection.dart` – Dependency injection configuration
- `test/` – Test files mirroring `lib/` structure
- `android/app/src/main/kotlin/` – Android native (monitoring service, overlay, content, prayer/adhan)
- `ios/` – iOS project and extensions
- `packages/` – Local packages (quran_library, device_apps)

## Configuration

- **Blocked apps & overlay interval** – Configured in-app (Settings). Stored in Hive/SharedPreferences and synced to native Android for the monitoring service.
- **Signing** – Use your own keystore and provisioning; do not commit `.p8`, `.jks`, `.cer`, or `.mobileprovision` (see `.gitignore`).

## API Documentation

Service API documentation is available in `docs/services/`:
- [PrayerService API](docs/services/prayer_service.md) - Prayer times calculation and tracking
- [FirebaseService API](docs/services/firebase_service.md) - Firebase and FCM initialization
- [AnalyticsService API](docs/services/analytics_service.md) - Local analytics and user event tracking
- Additional service documentation as needed

## Performance Benchmarks

Performance benchmarks and metrics are documented in `docs/performance/benchmarks.md`.

## License

See repository license if applicable.
