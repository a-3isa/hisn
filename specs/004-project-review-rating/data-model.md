# Data Model: Project Analysis Report

**Feature**: 004-project-review-rating  
**Date**: 2025-02-14

## Entities

### AnalysisReport

**Description**: The main deliverable containing project rating, weak points, and recommendations.

**Fields**:
- `reportDate` (string, ISO 8601 format: YYYY-MM-DD) - Date when analysis was performed
- `projectName` (string) - Name of project under review (e.g., "Hesn")
- `projectVersion` (string, optional) - Git commit hash or version tag at time of analysis
- `overallRating` (enum: "Strong" | "Adequate" | "Needs improvement") - Overall project rating
- `ratingRationale` (string) - Brief explanation of overall rating
- `dimensionRatings` (object) - Ratings for each dimension:
  - `codeQuality` (enum: "Strong" | "Adequate" | "Needs improvement")
  - `architecture` (enum: "Strong" | "Adequate" | "Needs improvement")
  - `testing` (enum: "Strong" | "Adequate" | "Needs improvement")
  - `documentation` (enum: "Strong" | "Adequate" | "Needs improvement")
  - `security` (enum: "Strong" | "Adequate" | "Needs improvement")
  - `performance` (enum: "Strong" | "Adequate" | "Needs improvement")
- `keyStrengths` (array of strings) - 3-5 key strengths
- `weakPoints` (array of WeakPoint) - List of identified weak points
- `recommendations` (array of Recommendation) - List of actionable recommendations
- `metadata` (object) - Analysis metadata:
  - `analyzer` (string) - Name/tool used for analysis
  - `analysisDuration` (string, optional) - Time taken to generate report
  - `scope` (string) - What was analyzed (e.g., "Hesn repository as-is")

**Validation Rules**:
- `reportDate` must be valid ISO 8601 date
- `overallRating` must be one of the three tier values
- `dimensionRatings` must have all six dimensions rated
- `weakPoints` array must have at least 3 items (per spec acceptance scenario)
- `recommendations` array must have at least 80% of weak points that admit a fix covered (per SC-004)

**State Transitions**: N/A (report is immutable once generated)

---

### WeakPoint

**Description**: A specific gap, risk, or concern identified in the project analysis.

**Fields**:
- `id` (string) - Unique identifier (e.g., "WP-001")
- `title` (string) - Clear, concise title of the weak point
- `category` (enum: "Code Quality" | "Architecture" | "Testing" | "Documentation" | "Security" | "Performance" | "Process") - Category classification
- `description` (string) - Plain-language description of what is weak
- `impact` (string) - Why it matters (risk, cost, maintainability, user experience)
- `evidence` (string, optional) - Code examples, metrics, or observations supporting the claim
- `severity` (enum: "Critical" | "High" | "Medium" | "Low", optional) - Severity level
- `admitsFix` (boolean) - Whether this weak point has an obvious fix (affects SC-004)

**Validation Rules**:
- `title` must be non-empty and descriptive
- `description` must be in plain language (understandable by non-technical stakeholders)
- `impact` must be non-empty (required per FR-003 and SC-002)
- `category` must be one of the defined values

**Relationships**:
- Many WeakPoint → Many Recommendation (many-to-many: a recommendation can address multiple weak points, a weak point can have multiple recommendations)

---

### Recommendation

**Description**: A concrete, actionable suggestion tied to the analysis.

**Fields**:
- `id` (string) - Unique identifier (e.g., "REC-001")
- `title` (string) - Clear action statement
- `addressesWeakPoints` (array of string) - IDs of weak points this recommendation addresses
- `priority` (enum: "High" | "Medium" | "Low") - Priority level
- `effortEstimate` (enum: "Small" | "Medium" | "Large") - Estimated effort
- `expectedOutcome` (string) - What "done" looks like (testable outcome)
- `nextSteps` (string, optional) - Specific first steps or owner suggestion
- `category` (enum: "Code Quality" | "Architecture" | "Testing" | "Documentation" | "Security" | "Performance" | "Process") - Category classification

**Validation Rules**:
- `title` must be an actionable statement (verb + object)
- `addressesWeakPoints` must reference valid WeakPoint IDs
- `expectedOutcome` must be testable and specific (per FR-004 and SC-003)
- `priority` and `effortEstimate` must be one of the defined values

**Relationships**:
- Many Recommendation → Many WeakPoint (many-to-many, via `addressesWeakPoints`)

---

## Relationships Summary

```
AnalysisReport
├── contains → WeakPoint[] (one-to-many)
├── contains → Recommendation[] (one-to-many)
└── has → DimensionRatings (composition)

WeakPoint ←→ Recommendation (many-to-many via addressesWeakPoints)
```

## Data Format

**Storage Format**: Markdown file (`.md`)

**Serialization**: The report is stored as a structured markdown document, not JSON or database. The data model above describes the logical structure that the markdown document should represent.

**Example Structure** (markdown representation):
```markdown
# Project Analysis Report - 2025-02-14

## Executive Summary
- Overall Rating: Adequate
- ...

## Detailed Analysis
### Code Quality
Rating: Adequate
...

## Weak Points
### WP-001: [Title]
Category: Code Quality
Description: ...
Impact: ...
Evidence: ...

## Recommendations
### REC-001: [Title]
Addresses: WP-001, WP-003
Priority: High
Effort: Medium
Expected Outcome: ...
```

## Notes

- This is a documentation artifact, not a database schema
- The markdown format allows human readability while maintaining structure
- IDs (WP-001, REC-001) enable cross-referencing between sections
- The model supports traceability: recommendations → weak points → analysis dimensions
