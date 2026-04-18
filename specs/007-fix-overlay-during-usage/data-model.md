# Data Model: Fix Overlay During Blocked App Usage

**Feature**: 007-fix-overlay-during-usage  
**Date**: 2026-02-18

## Entities

### Overlay Preference Setting

**Purpose**: Boolean preference that controls whether overlays appear during continued blocked app usage.

**Storage**:
- Flutter: `AppSettings.showOverlayDuringUsage` (boolean)
- Native: `SharedPreferences` key `"flutter.show_overlay_during_usage"` (boolean)

**Fields**:
- `showOverlayDuringUsage` (boolean): If true, overlays appear during usage; if false, only on app open

**Validation**:
- Default value: `true` (enabled by default)
- Must sync between Flutter and native Android
- Changes must take effect without app restart

**State Transitions**:
- User toggles setting in Flutter UI → `StorageService.saveSettings()` → Syncs to native → Native reads on next polling cycle

### Blocked App Session

**Purpose**: Tracks when a user is actively using a blocked app to distinguish between initial app open and continued usage.

**Storage**:
- In-memory: `overlayShownThisSession` (boolean), `lastBlockedPackageName` (String?)
- Persistent: `"last_session_package"` (String) in SharedPreferences

**Fields**:
- `overlayShownThisSession` (boolean): Whether overlay has been shown in current session
- `lastBlockedPackageName` (String?): Package name of last blocked app that showed overlay
- `lastSessionPackage` (String?, persistent): Persisted package name for service restart recovery

**Validation**:
- `overlayShownThisSession` is set to `true` when overlay is dismissed
- `overlayShownThisSession` is reset to `false` when:
  - User switches to different blocked app (new transition)
  - User leaves blocked apps entirely
  - Overlay is shown during usage (line 465) - enables next cycle
- `lastBlockedPackageName` matches `foregroundApp` for `sameSession` to be true

**State Transitions**:
1. **App Open (New Transition)**:
   - `overlayShownThisSession = false` → Overlay shows → On dismiss: `overlayShownThisSession = true`
   
2. **During Usage**:
   - `overlayShownThisSession = true` && `lastBlockedPackageName == foregroundApp` → `sameSession = true`
   - If preference enabled and interval elapsed → Overlay shows → `overlayShownThisSession = false` (before show)
   - On dismiss: `overlayShownThisSession = true` → Cycle repeats

3. **App Switch**:
   - User switches to different blocked app → `overlayShownThisSession = false`, `lastBlockedPackageName = newApp`
   - Treated as new transition

4. **Service Restart**:
   - Restore `lastBlockedPackageName` from `"last_session_package"`
   - Set `overlayShownThisSession = true` if package exists
   - Continue session tracking

## Relationships

- **Overlay Preference Setting** → **Blocked App Session**: Preference controls whether "during usage" logic executes
- **Blocked App Session** → **Overlay Display**: Session state determines if overlay shows on transition vs during usage

## Data Flow

```
User Toggles Setting (Flutter UI)
  ↓
StorageService.saveSettings()
  ↓
Sync to Native: SharedPreferences.setBool("flutter.show_overlay_during_usage", value)
  ↓
HesnMonitorService polling loop (every 500ms)
  ↓
Read preference: getBoolean(KEY_SHOW_OVERLAY_DURING_USAGE, true)
  ↓
Check session state: sameSession = overlayShownThisSession && (lastBlockedPackageName == foregroundApp)
  ↓
If sameSession && showDuringUsage && shouldShowOverlay() → Show overlay
```

## Validation Rules

1. Preference must be readable from native code with correct key
2. Preference changes must sync immediately (within polling interval)
3. Session state must persist across service restarts
4. Session state must reset correctly on app switches
5. `sameSession` calculation must be accurate for continued usage detection
