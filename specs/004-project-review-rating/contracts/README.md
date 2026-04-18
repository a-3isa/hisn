# Contracts: Project Analysis Report

**Feature**: 004-project-review-rating  
**Date**: 2025-02-14

## Overview

This feature produces a documentation artifact (markdown report), not an API or service contract. Therefore, no API contracts (OpenAPI, GraphQL, etc.) are applicable.

## Report Format Contract

The report follows a **markdown structure contract** rather than an API contract:

### Required Sections

1. **Executive Summary** - Must contain:
   - Overall rating (tier label)
   - Key strengths (3-5 items)
   - Critical weak points (3-5 items)
   - Top recommendations (3-5 items)

2. **Detailed Analysis** - Must contain ratings for:
   - Code Quality
   - Architecture
   - Testing
   - Documentation
   - Security
   - Performance

3. **Weak Points** - Each entry must have:
   - ID (WP-XXX format)
   - Title
   - Category
   - Description
   - Impact
   - Evidence (optional)

4. **Recommendations** - Each entry must have:
   - ID (REC-XXX format)
   - Title (actionable statement)
   - Addresses weak points (IDs)
   - Priority
   - Effort estimate
   - Expected outcome

### Format Validation

The report must:
- Be valid markdown (renders correctly)
- Be readable in under 30 minutes (SC-005)
- Use plain language (understandable by non-technical stakeholders)
- Be versioned (filename includes date: YYYY-MM-DD-project-analysis.md)

## File Naming Convention

Reports are stored as:
```
specs/004-project-review-rating/reports/YYYY-MM-DD-project-analysis.md
```

Where `YYYY-MM-DD` is the analysis date (ISO 8601).

## Cross-Reference Format

- Weak points referenced as: `WP-001`, `WP-002`, etc.
- Recommendations referenced as: `REC-001`, `REC-002`, etc.
- Recommendations link to weak points: `Addresses: WP-001, WP-003`

## Notes

- No API endpoints or service contracts needed
- Report is a static markdown file
- Validation is manual (review against spec requirements)
- Future automation may generate reports, but output format remains markdown
