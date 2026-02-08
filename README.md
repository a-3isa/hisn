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

## Build

- **Android (APK):** `flutter build apk`
- **Android (App Bundle):** `flutter build appbundle`
- **iOS:** `flutter build ios` (then open Xcode for signing/archive)

## Project structure

- `lib/` – Flutter app
  - `main.dart` – Entry point, overlay vs main app, navigation from native
  - `screens/` – Home, Quran, Adhkar, Settings, etc.
  - `services/` – Database, storage, content scheduling, app monitoring
  - `models/`, `widgets/`, `data/`, `utils/`, `l10n/`
- `android/app/src/main/kotlin/` – Android native (monitoring service, overlay, content, prayer/adhan)
- `ios/` – iOS project and extensions

## Configuration

- **Blocked apps & overlay interval** – Configured in-app (Settings). Stored in Hive/SharedPreferences and synced to native Android for the monitoring service.
- **Signing** – Use your own keystore and provisioning; do not commit `.p8`, `.jks`, `.cer`, or `.mobileprovision` (see `.gitignore`).

## License

See repository license if applicable.
