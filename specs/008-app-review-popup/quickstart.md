# Quickstart: In-App Store Review Prompt (008-app-review-popup)

**Feature branch**: `008-app-review-popup`

## Run the app (main app path)

Ensure you run the **main app** (not overlay). Overlay launches do not increment the open count and will not show the review prompt.

```bash
# From repo root
flutter run
```

On Android, launch the app from the launcher or `flutter run` so that `main()` takes the non-overlay path (`HesnAppLoader`).

## Test the prompt

1. **Reset state** (for repeated testing): Clear or set SharedPreferences keys:
   - `hesn_review_main_app_open_count` → 0 or desired value
   - `hesn_review_prompt_status` → `never_prompted` or `dismissed`
   - `hesn_review_prompt_last_dismissed_count` → (if dismissed) e.g. 4

2. **Trigger 4th open**: Open the app four times (cold start or background→foreground). On the 4th open, after the main screen is visible and a short delay, the review dialog should appear.

3. **Dismiss**: Dismiss the dialog. Open the app four more times; on the 8th open the dialog should appear again.

4. **Accept**: Tap "Review" to open the store. Dialog should not appear again on subsequent opens.

## Add dependency

```yaml
# pubspec.yaml
dependencies:
  in_app_review: ^2.0.11
```

Then run `flutter pub get`.

## Key files (after implementation)

- **Persistence**: `lib/services/storage_service.dart` — new keys for open count and prompt state.
- **Lifecycle / count**: Main app root or home — increment on cold start and on `didChangeAppLifecycleState` (resume).
- **Dialog**: New widget (e.g. in `lib/widgets/`) or inline in home; shown when eligible, after delay.
- **L10n**: `lib/l10n/app_en.arb`, `app_ar.arb` — strings for review title, message, buttons.
