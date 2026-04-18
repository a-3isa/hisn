# Implementation Plan: Project Analysis, Rating, and Recommendations

**Branch**: `004-project-review-rating` | **Date**: 2025-02-14 | **Spec**: [spec.md](./spec.md)  
**Input**: Feature specification from `/specs/004-project-review-rating/spec.md`

**Note**: This template is filled in by the `/speckit.plan` command. See `.specify/templates/commands/plan.md` for the execution workflow.

## Summary

This feature delivers a structured project analysis report that rates the Hesn codebase, identifies weak points with justifications, and provides actionable recommendations. The report is produced periodically (quarterly) as an internal-only document for mixed technical and non-technical stakeholders. The analysis uses tier labels (Strong / Adequate / Needs improvement) for consistent rating across reports.

**Technical Approach**: The analysis will be produced as a markdown document through a combination of automated code analysis tools and manual review. The report structure follows the spec requirements: rating, weak points, and recommendations sections.

## Technical Context

**Language/Version**: Markdown (report format), Python 3.x or Shell scripts (analysis automation), Dart 3.10.4 (analyzed codebase)  
**Primary Dependencies**: Code analysis tools (e.g., static analyzers, dependency checkers), documentation generators, git analysis tools  
**Storage**: N/A (report is a markdown file, versioned in git)  
**Testing**: Manual review of report completeness and quality against spec requirements  
**Target Platform**: Documentation artifact (markdown file), readable on any platform  
**Project Type**: Documentation/analysis tooling (not application code)  
**Performance Goals**: Report generation completes in reasonable time (< 1 hour for Hesn repo scope)  
**Constraints**: Report must be readable in under 30 minutes (SC-005), internal-only, plain language for mixed audience  
**Scale/Scope**: Hesn repository as-is (reference scope for "typical project size")

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

**Pre-Phase 0 Status**: ✅ PASS

**Rationale**: 
- This feature produces documentation/analysis, not application code
- No new code dependencies or architectural changes required
- No violation of existing project structure or principles
- The deliverable is a markdown document that can be versioned and reviewed like any other documentation

**Gates Evaluated**:
- No new application code or dependencies → ✅
- Documentation-only feature → ✅
- No impact on existing codebase structure → ✅

**Post-Phase 1 Status**: ✅ PASS

**Rationale**:
- Phase 1 design confirms documentation-only approach
- Data model defines markdown structure (no database or API contracts)
- No code generation or build-time dependencies introduced
- Report generation is manual process (future automation optional)
- All artifacts are markdown files in specs directory

**Gates Re-evaluated**:
- No new application code or dependencies → ✅ (confirmed)
- Documentation-only feature → ✅ (confirmed)
- No impact on existing codebase structure → ✅ (confirmed)
- Data model is logical structure, not database schema → ✅
- Contracts are markdown format contract, not API → ✅

## Project Structure

### Documentation (this feature)

```text
specs/004-project-review-rating/
├── plan.md              # This file (/speckit.plan command output)
├── research.md          # Phase 0 output (/speckit.plan command)
├── data-model.md        # Phase 1 output (/speckit.plan command)
├── quickstart.md        # Phase 1 output (/speckit.plan command)
├── contracts/           # Phase 1 output (/speckit.plan command) - N/A for documentation feature
└── tasks.md             # Phase 2 output (/speckit.tasks command - NOT created by /speckit.plan)
```

### Source Code (repository root)

**Note**: This feature does not add application code. The analysis report will be generated as a markdown file, likely stored in `docs/` or `specs/004-project-review-rating/` directory.

```text
docs/
└── project-analysis/
    └── [YYYY-MM-DD]-project-analysis.md  # Generated report (example naming)

# OR

specs/004-project-review-rating/
└── reports/
    └── [YYYY-MM-DD]-project-analysis.md  # Generated report (example naming)

# Analysis tooling (if automated scripts are created):
tools/
└── project-analysis/
    ├── analyze_codebase.sh  # or .py
    ├── generate_report.py
    └── templates/
        └── report-template.md
```

**Structure Decision**: The report will be stored in `specs/004-project-review-rating/reports/` directory with date-stamped filenames (e.g., `2025-02-14-project-analysis.md`). If automation scripts are created, they will be placed in `tools/project-analysis/` to keep them separate from application code.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations - this is a documentation-only feature with no code complexity impact.
