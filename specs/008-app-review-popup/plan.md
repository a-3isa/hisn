# Implementation Plan: In-App Store Review Prompt

**Branch**: `008-app-review-popup` | **Date**: 2025-02-21 | **Spec**: [spec.md](./spec.md)  
**Input**: Feature specification from `specs/008-app-review-popup/spec.md`

## Summary

Show a localized review-request popup after the main screen is visible on the 4th main-app open (cold start or resume); if the user dismisses, show again every 4 main-app opens. Only main-app launches count (overlay-only launches do not). Persist open count and prompt state via existing StorageService (SharedPreferences). Use the **in_app_review** package to open the store (see research.md); if opening fails, treat as dismissed. Popup appears after a short delay (e.g. 1–2 s) on the main screen (e.g. home).

## Technical Context

**Language/Version**: Dart 3.x / Flutter (SDK ^3.10.4)  
**Primary Dependencies**: flutter_riverpod, get_it/injectable, shared_preferences (existing); add in_app_review for store link  
**Storage**: SharedPreferences via StorageService (existing); new keys for review open count and prompt state  
**Testing**: flutter_test; widget/integration tests for prompt visibility and count logic  
**Target Platform**: iOS, Android (main app only; overlay path excluded)  
**Project Type**: Mobile (Flutter app with lib/, packages/)  
**Performance Goals**: No impact on startup; prompt shown after delay on home  
**Constraints**: Main-app-only open counting (no increment on overlay launch); offline-safe (persist state locally)  
**Scale/Scope**: Single feature; 2–3 new storage keys; one dialog widget; l10n strings (AR/EN)

**Store listing IDs for openStoreListing()**: Android uses the app’s `applicationId` (e.g. from `android/app/build.gradle.kts`, currently `com.ahmed.hisn`). iOS requires the numeric App Store ID from App Store Connect (General → App Information → Apple ID). Use these when calling `in_app_review`’s `openStoreListing(appStoreId: '...')` so the correct store page opens on each platform.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

Constitution at `.specify/memory/constitution.md` is still template-only (placeholders). No concrete gates enforced. No violations introduced by this feature.

## Project Structure

### Documentation (this feature)

```text
specs/008-app-review-popup/
├── plan.md              # This file
├── research.md          # Phase 0 output
├── data-model.md        # Phase 1 output
├── quickstart.md        # Phase 1 output
├── contracts/           # Phase 1 output (local state contract)
└── tasks.md             # Phase 2 output (/speckit.tasks - not created by /speckit.plan)
```

### Source Code (repository root)

```text
lib/
├── main.dart                    # Entry; isOverlay → OverlayApp | HesnAppLoader (no count in overlay)
├── screens/
│   └── home_screen.dart         # Show review dialog after delay when eligible
├── services/
│   └── storage_service.dart     # New keys: review main-app open count, prompt state
├── widgets/                     # New: review request dialog (or inline in home)
├── l10n/
│   ├── app_en.arb
│   └── app_ar.arb               # New strings for review title, message, buttons
└── providers/
    └── app_state_providers.dart # Optional: review prompt state provider

packages/
└── (existing)
```

**Structure Decision**: Mobile Flutter app. Review logic lives in lib/: persist via StorageService, show dialog from main app shell (e.g. HomeScreen or root after home is visible). Overlay path is already separate in main.dart (OverlayApp); only the HesnAppLoader path runs the main app, so open counting and prompt are confined to that path.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

None.
