# Data Model: 009-select-all-content-type

**Branch**: `009-select-all-content-type` | **Spec**: [spec.md](./spec.md)

This feature does not introduce new entities; it refines usage of existing persisted state and adds UI state for the select-all control.

## Entities (from spec)

### App selection set (existing)

- **Representation**: Set of app package identifiers (strings) the user has chosen to protect.
- **Persistence**: `StorageService.loadBlockedApps()` / `saveBlockedApps(List<BlockedApp>)`; native sync via `saveBlockedAppsListForNative` (e.g. key `blocked_apps_list`).
- **Validation**: Same as today; no new rules. Select all / Deselect all only add or remove members in bulk; scope is either full list or currently visible (filtered) list.
- **Lifecycle**: Loaded on app selection screen init; updated on toggle or bulk select/deselect; saved and synced to native on each change (including bulk).

### Content type preference (existing)

- **Representation**: User choice among Quran only, Adhkar only, or Both. Stored as `contentPreferences` in `AppSettings` (e.g. `['quran']`, `['adhkar']`, or `['quran','adhkar']`).
- **Persistence**: Via `StorageService.saveSettings` / `loadSettings`; keys include `content_enabled_quran`, `content_enabled_adhkar` (or equivalent in settings JSON).
- **Validation**: Only these three combinations are valid; default is Quran only.
- **Lifecycle**: Read whenever content is selected or displayed (ContentScheduler, overlay, notification, in-app surfaces). Change takes effect immediately for next and subsequent content (no restart).

## UI state (in-memory, not persisted)

### Select-all control state

- **Label**: "Select all" when not all in-scope apps are selected; "Deselect all" when all in-scope are selected.
- **Enabled**: True when the app list has finished loading and is non-empty; false when list is empty or still loading.
- **Scope**: "In scope" = full list when no search/filter; = currently visible (filtered) list when search/filter is active.
- **No new persistence**: This is derived from `_selectedPackages` and `_filteredApps` / `_allApps` on the app selection screen.

## State transitions

- **Bulk select**: User taps "Select all" → add all in-scope packages to `_selectedPackages` → persist via `saveBlockedApps` + `saveBlockedAppsListForNative` → sync to native.
- **Bulk deselect**: User taps "Deselect all" → remove all in-scope packages from `_selectedPackages` → same persist + sync.
- **Content type change**: User changes setting in Settings → `saveSettings` → next `scheduleNextContent` and any content display read updated settings; fallback path may show other type only when selected type has no content.
