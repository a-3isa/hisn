# Research: 009-select-all-content-type

**Branch**: `009-select-all-content-type` | **Date**: 2026-02-26

## Decisions

### 1. Select all / Deselect all implementation

- **Decision**: Single toggle control in the app bar (or equivalent) of the app selection screen; label "Select all" when not all in-scope apps are selected, "Deselect all" when all in-scope are selected. Scope = full list when no filter, else currently visible (filtered) list. Persist via existing `StorageService.saveBlockedApps` / `saveBlockedAppsListForNative` after each bulk action.
- **Rationale**: Matches clarified spec (one control, scoped to visible when filtered). Reusing existing save path keeps native and overlay in sync without new APIs.
- **Alternatives considered**: Two separate buttons (rejected per clarification); applying to full list when filtered (rejected per clarification).

### 2. Content type enforcement in all code paths

- **Decision**: In `ContentScheduler`, ensure the fallback path that uses `ContentManager().allContent` and `_selectContent(allContent)` filters `allContent` by current settings (`isQuranEnabled` / `isAdhkarEnabled`) before selection. When only one type is enabled and no content of that type is available, allow fallback to the other type (per spec). Other paths (primary Quran/Adhkar scheduling) already respect settings.
- **Rationale**: FR-007 requires every path that selects or displays content to respect content type; the fallback pool was the gap. Fallback-to-other-type avoids blank screens when data is missing.
- **Alternatives considered**: Generic "no content" message when selected type empty (rejected per user: show other type).

### 3. Localization

- **Decision**: Add l10n keys for the new toggle label (e.g. `app_selection_select_all`, `app_selection_deselect_all`) in `app_en.arb` and `app_ar.arb`; use generated `AppLocalizations` in the app selection screen. No hardcoded English strings for this feature.
- **Rationale**: Spec FR-001c and clarification require localization; app already uses Flutter l10n.
- **Alternatives considered**: English-only (rejected per clarification).

### 4. Empty / loading state for Select all

- **Decision**: Control is always visible; disabled when the app list is empty or still loading; enabled when the list has loaded. No persistence of "all selected" when list is empty.
- **Rationale**: Per clarification (Option B); stable UI and clear semantics.
- **Alternatives considered**: Hide control when empty/loading (rejected per clarification).

### 5. No new APIs or storage schemas

- **Decision**: Use existing blocked-apps persistence and settings (content preferences). No new REST or platform APIs. Optional: document in contracts the keys and content-filter behavior for this feature.
- **Rationale**: Feature is in-app UI and in-process content filtering; existing storage and native bridge suffice.
- **Alternatives considered**: New endpoint for bulk select (rejected; local-only feature).
