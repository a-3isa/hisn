# Implementation Plan: Fix Overlay During Blocked App Usage

**Branch**: `007-fix-overlay-during-usage` | **Date**: 2026-02-18 | **Spec**: [spec.md](spec.md)
**Input**: Feature specification from `/specs/007-fix-overlay-during-usage/spec.md`

**Note**: This template is filled in by the `/speckit.plan` command. See `.specify/templates/commands/plan.md` for the execution workflow.

## Summary

Fix the Android overlay feature so that when "Show overlay during usage" is enabled, overlays appear periodically during continued blocked app usage (not just on initial app open). The feature exists but is not working correctly - likely due to session tracking logic or preference reading issues in `HesnMonitorService.kt`.

## Technical Context

**Language/Version**: Kotlin 1.x (Android), Dart 3.10.4 (Flutter)  
**Primary Dependencies**: Flutter, Android Accessibility Service, SharedPreferences, Riverpod  
**Storage**: SharedPreferences (Flutter) syncing to Android SharedPreferences via MethodChannel  
**Testing**: flutter_test (Flutter), JUnit/Android Test (Kotlin)  
**Target Platform**: Android (API level 21+)  
**Project Type**: Mobile (Flutter + native Android)  
**Performance Goals**: Overlay checks every 500ms polling interval, preference reads should be <10ms  
**Constraints**: Must work with existing overlay system, maintain backward compatibility, respect interruption interval settings  
**Scale/Scope**: Single mobile app, ~1000 lines of Kotlin service code, existing overlay infrastructure  

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

**Note**: Constitution file appears to be a template. Proceeding with standard mobile app development practices:
- Code changes should be minimal and focused on the bug fix
- Maintain existing architecture patterns
- Ensure preference syncing works correctly
- Session tracking logic must be correct

**Gates**: ✅ PASS - No violations detected. This is a bug fix within existing architecture.

**Post-Phase 1 Re-check**: ✅ PASS - Design maintains existing patterns, no architectural changes required.

## Project Structure

### Documentation (this feature)

```text
specs/007-fix-overlay-during-usage/
├── plan.md              # This file (/speckit.plan command output)
├── research.md          # Phase 0 output (/speckit.plan command)
├── data-model.md        # Phase 1 output (/speckit.plan command)
├── quickstart.md        # Phase 1 output (/speckit.plan command)
├── contracts/           # Phase 1 output (/speckit.plan command)
└── tasks.md             # Phase 2 output (/speckit.tasks command - NOT created by /speckit.plan)
```

### Source Code (repository root)

```text
android/app/src/main/kotlin/com/ahmed/hisn/
├── HesnMonitorService.kt    # Main service - overlay logic (needs fix)
├── Constants.kt             # Preference keys (already has KEY_SHOW_OVERLAY_DURING_USAGE)
└── OverlayService.kt        # Overlay display service (no changes needed)

lib/
├── services/
│   └── storage_service.dart  # Preference syncing (verify working)
├── models/
│   └── app_settings.dart     # AppSettings model (has showOverlayDuringUsage)
└── screens/
    └── settings_screen.dart   # Settings UI (already has toggle)

tests/
└── [existing test structure]
```

**Structure Decision**: Existing Flutter + native Android structure. Changes limited to:
1. `HesnMonitorService.kt` - Fix session tracking and preference reading logic
2. `storage_service.dart` - Verify preference syncing (likely already correct)
3. Add tests for the fixed behavior

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations - this is a focused bug fix within existing architecture.

## Phase Completion Status

### Phase 0: Research ✅ Complete
- **research.md**: Created with problem analysis, root cause investigation, and implementation approach
- **Key Finding**: Preference keys appear correct (Flutter auto-adds "flutter." prefix). Issue likely in session tracking logic or preference reading timing.
- **Next Steps**: Add comprehensive logging to diagnose actual issue

### Phase 1: Design & Contracts ✅ Complete
- **data-model.md**: Documented Overlay Preference Setting and Blocked App Session entities
- **contracts/README.md**: Documented existing contracts (no new APIs needed)
- **quickstart.md**: Created implementation guide with debugging steps
- **Agent Context**: Updated `.cursor/rules/specify-rules.mdc` with new technologies

### Phase 2: Tasks ⏳ Pending
- **tasks.md**: To be created by `/speckit.tasks` command
- Will break down implementation into specific, actionable tasks

## Implementation Summary

This is a bug fix for the Android overlay "during usage" feature. The implementation will:

1. **Add diagnostic logging** to understand current behavior
2. **Verify preference syncing** between Flutter and native
3. **Review and fix session tracking logic** if needed
4. **Test thoroughly** with manual test flows

**Estimated Complexity**: Low - Focused bug fix, minimal code changes expected
**Risk Level**: Low - Changes are isolated to logging and potential session tracking fixes
