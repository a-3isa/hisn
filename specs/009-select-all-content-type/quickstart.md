# Quickstart: 009-select-all-content-type

**Branch**: `009-select-all-content-type`

## Run the app

From repo root:

```bash
flutter pub get
flutter run
```

(Select Android or iOS device/emulator as needed.)

## Verify Select all / Deselect all

1. Open the app and go to the **App selection** screen (e.g. from Home or Settings).
2. Confirm a single control shows **"Select all"** when not all listed apps are selected.
3. Tap **Select all** → all apps in the current list (or all visible if search is active) become selected; control label switches to **"Deselect all"**.
4. Tap **Deselect all** → all in-scope apps become deselected; label switches back to **"Select all"**.
5. With search/filter active, repeat; confirm only visible (filtered) apps are selected/deselected.
6. Leave the screen and return; confirm selection state is unchanged.
7. Trigger an overlay or native flow that uses the blocked-app list; confirm the same set is used.

## Verify Content type integration

1. Open **Settings** → find **Content type** (Quran only / Adhkar only / Both).
2. Set to **Quran only**. Trigger overlays or content notifications multiple times; confirm only Quran content appears (when Quran content is available).
3. Set to **Adhkar only**. Trigger content; confirm only Adhkar appears when available.
4. Set to **Both**; confirm either type can appear.
5. Change content type and immediately trigger content again; confirm the new preference applies without restarting the app.
6. (Optional) With "Quran only" and no Quran content available, confirm the app may show Adhkar as fallback (per spec).

## Run tests

```bash
flutter test test/screens/app_selection_screen_test.dart
flutter test test/services/content_scheduler_test.dart
```

Add or extend tests for: select-all scope (full vs filtered), empty/loading disabled state, persistence; content scheduler filtering and fallback by content type.

## Performance check (optional)

On a device with a large number of installed apps (100+), open the app selection screen and tap "Select all". Confirm the selection completes and the UI updates in under 500ms (should feel instant). Repeat with "Deselect all".
