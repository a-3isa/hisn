# Tasks: Project Analysis, Rating, and Recommendations

**Input**: Design documents from `/specs/004-project-review-rating/`  
**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: Manual review tasks only - no automated tests for this documentation feature.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Reports stored in: `specs/004-project-review-rating/reports/`
- Templates stored in: `specs/004-project-review-rating/templates/` (if created)
- Analysis tooling (if automated): `tools/project-analysis/`

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Project initialization and basic structure for report generation

- [x] T001 Create reports directory structure at specs/004-project-review-rating/reports/
- [x] T002 Create report template structure based on research.md format in specs/004-project-review-rating/templates/report-template.md
- [x] T003 [P] Document analysis methodology and tools in specs/004-project-review-rating/ANALYSIS_METHODOLOGY.md

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core infrastructure that MUST be complete before ANY user story can be implemented

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [x] T004 Setup analysis environment: verify git access, Dart/Flutter toolchain, and analysis tools availability
- [x] T005 [P] Run automated code analysis: execute `flutter analyze` and capture output to specs/004-project-review-rating/analysis-output.txt
- [x] T006 [P] Collect git metrics: run `git log --stat`, `git shortlog -sn`, and `git rev-parse HEAD` to capture repository statistics
- [x] T007 [P] Analyze project structure: document directory layout, file counts, and key modules in specs/004-project-review-rating/structure-analysis.md
- [x] T008 Review codebase architecture: manually review lib/, android/, ios/ directories and document patterns, dependencies, and organization
- [x] T009 Review documentation: assess README.md, code comments, and inline documentation quality

**Checkpoint**: Foundation ready - analysis data collected, user story implementation can now begin

---

## Phase 3: User Story 1 - Receive a Structured Project Analysis with Rating (Priority: P1) 🎯 MVP

**Goal**: Produce a structured analysis document that includes an overall project rating using tier labels (Strong / Adequate / Needs improvement). The rating is clear, consistent, and supported by the analysis.

**Independent Test**: Request a project review; confirm the deliverable includes a single overall rating (e.g. scale or grade) and that the rating is explained in the analysis.

### Implementation for User Story 1

- [x] T010 [US1] Create Executive Summary section in specs/004-project-review-rating/reports/[YYYY-MM-DD]-project-analysis.md with overall rating field
- [x] T011 [US1] Analyze code quality dimension: review code structure, readability, maintainability and assign tier rating (Strong/Adequate/Needs improvement)
- [x] T012 [US1] Analyze architecture dimension: review design patterns, separation of concerns, scalability and assign tier rating
- [x] T013 [US1] Analyze testing dimension: review test coverage, test quality, automation and assign tier rating
- [x] T014 [US1] Analyze documentation dimension: review README, code comments, API docs and assign tier rating
- [x] T015 [US1] Analyze security dimension: review dependencies, practices, vulnerabilities and assign tier rating
- [x] T016 [US1] Analyze performance dimension: review app responsiveness, resource usage and assign tier rating
- [x] T017 [US1] Determine overall project rating: synthesize dimension ratings into single tier label (Strong/Adequate/Needs improvement) with rationale
- [x] T018 [US1] Write rating rationale: explain overall rating in plain language tied to dimension analysis in specs/004-project-review-rating/reports/[YYYY-MM-DD]-project-analysis.md
- [x] T019 [US1] Create Detailed Analysis section: document all six dimension ratings with brief explanations in specs/004-project-review-rating/reports/[YYYY-MM-DD]-project-analysis.md
- [x] T020 [US1] Validate rating clarity: ensure a reader can state the overall rating in one sentence within 2 minutes (per SC-001)

**Checkpoint**: At this point, User Story 1 should be complete - report contains overall rating with clear explanation

---

## Phase 4: User Story 2 - See Clearly Identified Weak Points (Priority: P2)

**Goal**: Identify and list weak points (gaps, risks, or areas of concern) clearly with justifications. Each weak point is described in plain language so non-technical stakeholders understand what is wrong and why it matters.

**Independent Test**: Read the analysis; confirm every listed weak point has a short justification (why it is a weakness and what impact it has).

### Implementation for User Story 2

- [x] T021 [US2] Create Weak Points section header in specs/004-project-review-rating/reports/[YYYY-MM-DD]-project-analysis.md
- [x] T022 [US2] Identify code quality weak points: review analysis output and codebase to find gaps, risks, or concerns in code structure, readability, maintainability
- [x] T023 [US2] Identify architecture weak points: find gaps in design patterns, separation of concerns, scalability concerns
- [x] T024 [US2] Identify testing weak points: find gaps in test coverage, test quality, or automation
- [x] T025 [US2] Identify documentation weak points: find gaps in README, code comments, or API documentation
- [x] T026 [US2] Identify security weak points: find gaps in dependencies, practices, or vulnerabilities
- [x] T027 [US2] Identify performance weak points: find gaps in app responsiveness or resource usage
- [x] T028 [US2] Document weak point WP-001: write title, category, description (plain language), impact statement, and evidence in specs/004-project-review-rating/reports/[YYYY-MM-DD]-project-analysis.md
- [x] T029 [US2] Document weak point WP-002: write title, category, description (plain language), impact statement, and evidence
- [x] T030 [US2] Document weak point WP-003: write title, category, description (plain language), impact statement, and evidence
- [x] T031 [US2] Document additional weak points: ensure at least 3 total weak points identified (per acceptance scenario), document each with WP-XXX ID format
- [x] T032 [US2] Validate weak point justifications: ensure every weak point has impact statement explaining why it matters (per SC-002, 100% coverage required)
- [x] T033 [US2] Validate readability: ensure weak points are understandable by non-technical stakeholders (plain language, no jargon)

**Checkpoint**: At this point, User Story 2 should be complete - report contains at least 3 weak points, each with clear justification and impact

---

## Phase 5: User Story 3 - Receive Actionable Recommendations (Priority: P3)

**Goal**: Provide concrete recommendations that address weak points or improvement areas. Each recommendation is actionable (someone can decide to do it and know what "done" looks like) and is traceable to the analysis (weak point or goal).

**Independent Test**: Read the recommendations; confirm each can be assigned and completed (has a clear action and outcome).

### Implementation for User Story 3

- [x] T034 [US3] Create Recommendations section header in specs/004-project-review-rating/reports/[YYYY-MM-DD]-project-analysis.md
- [x] T035 [US3] Map weak points to recommendations: identify which weak points admit fixes and require recommendations (per SC-004, at least 80% coverage)
- [x] T036 [US3] Generate recommendation REC-001: write actionable title (verb + object), link to weak point(s), assign priority (High/Medium/Low), effort estimate (Small/Medium/Large), expected outcome (testable), and next steps
- [x] T037 [US3] Generate recommendation REC-002: write actionable title, link to weak point(s), assign priority, effort estimate, expected outcome, and next steps
- [x] T038 [US3] Generate recommendation REC-003: write actionable title, link to weak point(s), assign priority, effort estimate, expected outcome, and next steps
- [x] T039 [US3] Generate additional recommendations: ensure at least 80% of fixable weak points have corresponding recommendations (per SC-004)
- [x] T040 [US3] Validate recommendation actionability: ensure each recommendation has clear action statement and testable expected outcome (per SC-003, 100% coverage required)
- [x] T041 [US3] Validate traceability: ensure recommendations link to weak points using WP-XXX IDs in addressesWeakPoints field
- [x] T042 [US3] Document weak points without recommendations: for weak points that don't admit fixes, state why no recommendation is given (per edge case handling)

**Checkpoint**: At this point, User Story 3 should be complete - report contains actionable recommendations linked to weak points

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final validation, formatting, and quality checks

- [x] T043 [P] Validate report structure: ensure Executive Summary, Detailed Analysis, Weak Points, and Recommendations sections are present
- [x] T044 [P] Validate report completeness: verify all required fields from data-model.md are present (reportDate, projectName, overallRating, dimensionRatings, weakPoints, recommendations)
- [x] T045 Validate report readability: test that report can be read in under 30 minutes (per SC-005) - read through and time the exercise
- [x] T046 Validate plain language: review report for jargon and ensure technical terms are explained for non-technical stakeholders (per FR-005)
- [x] T047 [P] Add report metadata: include reportDate (ISO 8601), projectName ("Hesn"), projectVersion (git commit hash), analyzer name, and scope in specs/004-project-review-rating/reports/[YYYY-MM-DD]-project-analysis.md
- [x] T048 [P] Format report markdown: ensure proper markdown formatting, headers, lists, and cross-references (WP-XXX, REC-XXX) render correctly
- [x] T049 Validate acceptance scenarios: manually verify all acceptance scenarios from spec.md are met:
  - US1: Rating present and explained
  - US2: At least 3 weak points identified with justifications
  - US3: Recommendations are actionable and linked to weak points
- [x] T050 Final review: perform complete read-through of report, check for typos, consistency, and overall quality

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3+)**: All depend on Foundational phase completion
  - User stories can proceed sequentially in priority order (P1 → P2 → P3)
  - US2 depends on US1 (weak points reference rating context)
  - US3 depends on US2 (recommendations link to weak points)
- **Polish (Phase 6)**: Depends on all user stories being complete

### User Story Dependencies

- **User Story 1 (P1)**: Can start after Foundational (Phase 2) - No dependencies on other stories
- **User Story 2 (P2)**: Depends on US1 completion - Weak points should reference rating context
- **User Story 3 (P3)**: Depends on US2 completion - Recommendations must link to weak points

### Within Each User Story

- Analysis tasks before documentation tasks
- Dimension analysis before overall rating
- Weak point identification before documentation
- Recommendation generation after weak point documentation
- Validation tasks at end of each story phase

### Parallel Opportunities

- All Setup tasks marked [P] can run in parallel (T002, T003)
- Foundational analysis tasks marked [P] can run in parallel (T005, T006, T007)
- Dimension analysis tasks within US1 marked [P] can run in parallel (T011-T016)
- Weak point identification tasks within US2 marked [P] can run in parallel (T022-T027)
- Polish validation tasks marked [P] can run in parallel (T043, T044, T047, T048)

---

## Parallel Example: User Story 1

```bash
# Launch all dimension analysis tasks together:
Task: "Analyze code quality dimension: review code structure, readability, maintainability and assign tier rating"
Task: "Analyze architecture dimension: review design patterns, separation of concerns, scalability and assign tier rating"
Task: "Analyze testing dimension: review test coverage, test quality, automation and assign tier rating"
Task: "Analyze documentation dimension: review README, code comments, API docs and assign tier rating"
Task: "Analyze security dimension: review dependencies, practices, vulnerabilities and assign tier rating"
Task: "Analyze performance dimension: review app responsiveness, resource usage and assign tier rating"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1 (Rating)
4. **STOP and VALIDATE**: Review report - does it include overall rating with explanation?
5. Share with stakeholders for feedback

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 (Rating) → Validate independently → Share (MVP!)
3. Add User Story 2 (Weak Points) → Validate independently → Share
4. Add User Story 3 (Recommendations) → Validate independently → Share
5. Polish and finalize → Complete report ready

### Sequential Strategy (Recommended)

Since this is a documentation feature with dependencies:
1. Complete Setup + Foundational together
2. Complete User Story 1 (Rating) - establishes baseline
3. Complete User Story 2 (Weak Points) - builds on rating context
4. Complete User Story 3 (Recommendations) - links to weak points
5. Polish and finalize

---

## Notes

- [P] tasks = different analysis areas or validation checks, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Report filename format: `[YYYY-MM-DD]-project-analysis.md` (use actual date)
- Weak point IDs: WP-001, WP-002, WP-003, etc.
- Recommendation IDs: REC-001, REC-002, REC-003, etc.
- Cross-reference weak points and recommendations using IDs
- Commit report after each user story completion for versioning
- Stop at any checkpoint to validate story independently
- Avoid: vague weak points without impact, non-actionable recommendations, missing cross-references
