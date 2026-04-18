# Research: Fix Overlay During Blocked App Usage

**Feature**: 007-fix-overlay-during-usage  
**Date**: 2026-02-18

## Problem Analysis

### Current Implementation Review

The overlay "during usage" feature exists in `HesnMonitorService.kt` (lines 458-467) but is not working correctly. Analysis of the code reveals:

1. **Preference Syncing**: ✅ Working
   - Flutter syncs `showOverlayDuringUsage` to native via `storage_service.dart` (line 280-283)
   - Key: `"show_overlay_during_usage"` (without "flutter." prefix in native)
   - Native reads: `KEY_SHOW_OVERLAY_DURING_USAGE = "flutter.show_overlay_during_usage"` (with "flutter." prefix)

2. **Session Tracking Logic**: ⚠️ Potential Issue
   - Line 440: `sameSession = overlayShownThisSession && (lastBlockedPackageName == foregroundApp)`
   - Line 459: Checks `sameSession` to determine if showing during usage
   - Line 465: Sets `overlayShownThisSession = false` BEFORE showing overlay
   - This might cause timing issues

3. **Preference Key Analysis**: ✅ Likely Correct
   - Flutter writes via `SharedPreferences.setBool('show_overlay_during_usage', ...)`
   - Flutter's `shared_preferences` plugin automatically adds "flutter." prefix when storing
   - Native reads: `KEY_SHOW_OVERLAY_DURING_USAGE = "flutter.show_overlay_during_usage"`
   - **Keys should match** - Flutter auto-adds prefix, native expects prefix

### Root Cause Analysis

**Decision**: After code analysis, the preference key sync appears correct. Flutter's `shared_preferences` plugin automatically adds "flutter." prefix, and native code reads with the prefix. The bug is likely in the session tracking logic or preference reading timing.

**Potential Issues**:
1. **Session State Logic**: Line 465 sets `overlayShownThisSession = false` BEFORE showing overlay, which might cause timing issues
2. **Preference Reading**: Preference is read every 500ms in polling loop - should work but might have race conditions
3. **Default Value**: Native reads with `default = true`, so if preference doesn't exist, it defaults to enabled (correct behavior)
4. **State Persistence**: When service restarts, session state restoration might not align with preference state

**Rationale**: 
- Preference keys appear to match (Flutter auto-adds prefix)
- Other preferences using same pattern work (e.g., `interruption_interval_minutes`)
- Issue is more likely in session tracking or state management

**Alternatives considered**:
1. Fix preference key - rejected (keys appear correct)
2. Fix session tracking logic - **PRIMARY FOCUS** (most likely issue)
3. Add comprehensive logging - **CHOSEN** (to diagnose actual issue)

### Additional Issues Found

1. **Session State Persistence**: When service restarts, session state is restored from `"last_session_package"` but `overlayShownThisSession` might not align correctly with timing requirements.

2. **Preference Reading Location**: The preference is read inside the polling loop (line 460) every 500ms. This is fine for performance but means changes take effect on next poll cycle.

## Technical Decisions

### Decision 1: Fix Preference Key Sync

**Decision**: Update `storage_service.dart` to write preference with "flutter." prefix to match native expectations.

**Rationale**: Maintains consistency with how other preferences are stored and read. Native code already expects "flutter." prefix.

**Alternatives considered**:
- Change native to read without prefix: Would require changing Constants.kt and risk breaking other preferences
- Use different sync mechanism: Adds unnecessary complexity

### Decision 2: Verify Session Tracking Logic

**Decision**: Keep existing session tracking logic but add logging to verify it works correctly after preference fix.

**Rationale**: The session tracking logic appears sound - the issue is likely just the preference not being read. However, we should verify the flow:
1. User opens app → overlay shows → `overlayShownThisSession` set to true on dismiss
2. User continues → `sameSession = true` → checks preference → shows overlay if enabled
3. Overlay shows → `overlayShownThisSession` reset to false before show → set to true on dismiss
4. Cycle repeats

**Alternatives considered**:
- Rewrite session tracking: Unnecessary if preference fix resolves issue
- Add time-based session tracking: Adds complexity, current approach should work

### Decision 3: Add Diagnostic Logging

**Decision**: Add comprehensive logging around preference reading and session tracking to aid debugging.

**Rationale**: If preference fix doesn't resolve issue, logs will help identify the actual problem.

**Alternatives considered**:
- No logging: Would make debugging harder if issue persists

## Implementation Approach

1. **Add comprehensive logging** in `HesnMonitorService.kt`:
   - Log when preference is read (line 461)
   - Log the actual value read (true/false)
   - Log session state transitions (`overlayShownThisSession`, `lastBlockedPackageName`)
   - Log when `sameSession` is calculated and its value
   - Log when "during usage" branch is entered vs skipped

2. **Verify preference sync**:
   - Add logging in `storage_service.dart` to confirm preference is written
   - Verify preference key matches between Flutter and native
   - Test that preference changes are reflected immediately

3. **Review session tracking logic**:
   - Verify `overlayShownThisSession` is set correctly on overlay dismiss
   - Verify `sameSession` calculation is correct
   - Check if timing of `overlayShownThisSession = false` (line 465) causes issues

4. **Test edge cases**:
   - Service restart during blocked app session
   - Preference change while blocked app is open
   - Multiple overlay cycles during same session

## Testing Strategy

1. **Unit Test**: Verify preference key matches between Flutter and native
2. **Integration Test**: 
   - Enable setting in Flutter
   - Verify native reads correct value
   - Open blocked app, dismiss overlay
   - Wait for interval, verify overlay appears
3. **Manual Test**: Full user flow with logging enabled

## Dependencies

- Existing `shared_preferences` plugin behavior (adds "flutter." prefix)
- Existing preference syncing mechanism in `storage_service.dart`
- Existing session tracking in `HesnMonitorService.kt`

## Risks

- **Low Risk**: Preference key fix is straightforward
- **Medium Risk**: If session tracking has additional bugs, they'll be revealed after preference fix
- **Mitigation**: Comprehensive logging will help identify any remaining issues
