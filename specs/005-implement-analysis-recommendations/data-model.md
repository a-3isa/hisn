# Data Model: Implement Analysis Recommendations

**Feature**: 005-implement-analysis-recommendations  
**Date**: 2026-02-16

## Entities

### TestFile

**Description**: A test file that validates functionality of a service, screen, or component.

**Fields**:
- `path` (string) - File path relative to repository root (e.g., "test/services/prayer_service_test.dart")
- `type` (enum: "unit" | "widget" | "integration") - Type of test
- `target` (string) - Path to the file being tested (e.g., "lib/services/prayer_service.dart")
- `coverage` (number, optional) - Percentage of target file covered by this test

**Validation Rules**:
- `path` must be in `test/` directory
- `path` must mirror structure of `lib/` directory
- `target` must reference an existing file in `lib/`

**State Transitions**: N/A (test files are created and maintained)

---

### TestCoverage

**Description**: Measurement of code coverage for services and critical screens.

**Fields**:
- `scope` (enum: "services" | "screens" | "overall") - What is being measured
- `percentage` (number) - Coverage percentage (0-100)
- `measuredDate` (string, ISO 8601) - When measurement was taken
- `target` (number) - Target coverage percentage (e.g., 60)

**Validation Rules**:
- `percentage` must be between 0 and 100
- `target` must be at least 60 for services and screens (per FR-001)

**State Transitions**: Coverage increases as tests are added

---

### StaticAnalysisIssue

**Description**: A code quality issue identified by Flutter analyzer.

**Fields**:
- `id` (string) - Unique identifier (e.g., from analyzer output)
- `file` (string) - File path where issue occurs
- `line` (number) - Line number
- `type` (enum: "unawaited_futures" | "unused_import" | "dead_code" | "prefer_const_constructors" | "other") - Issue type
- `severity` (enum: "error" | "warning" | "info") - Severity level
- `message` (string) - Analyzer message
- `status` (enum: "open" | "fixed" | "documented") - Resolution status
- `resolution` (string, optional) - How issue was resolved

**Validation Rules**:
- `file` must reference existing file
- `status` must be "fixed" or "documented" for completion

**State Transitions**: open → fixed (resolved) or open → documented (intentionally kept)

---

### PerformanceBenchmark

**Description**: A baseline measurement for a key operation.

**Fields**:
- `operation` (string) - Name of operation (e.g., "database_query_quran_page")
- `metric` (string) - Metric name (e.g., "duration_ms", "cache_hit_rate")
- `value` (number) - Baseline value
- `unit` (string) - Unit of measurement (e.g., "ms", "percent")
- `measuredDate` (string, ISO 8601) - When benchmark was established
- `context` (string, optional) - Additional context (device, data size, etc.)

**Validation Rules**:
- `operation` must be clearly named
- `value` must be a positive number
- `unit` must be specified

**State Transitions**: N/A (benchmarks are established and updated)

---

### DocumentationSection

**Description**: A section of project documentation (README or API docs).

**Fields**:
- `file` (string) - File path (e.g., "README.md", "docs/services/prayer_service.md")
- `section` (string) - Section name (e.g., "Architecture Overview", "Development Workflow")
- `content` (string) - Markdown content
- `lastUpdated` (string, ISO 8601) - Last update date

**Validation Rules**:
- `file` must be a markdown file
- `content` must be valid markdown
- Required sections per spec: Architecture Overview, Development Workflow, Contribution Guidelines

**State Transitions**: Content updated as documentation evolves

---

## Relationships Summary

```
TestFile
├── measures → TestCoverage (many-to-one: multiple test files contribute to coverage)
└── targets → SourceFile (one-to-one: each test file tests one source file)

StaticAnalysisIssue
└── locatedIn → SourceFile (many-to-one: multiple issues per file)

PerformanceBenchmark
└── measures → Operation (one-to-one: each benchmark measures one operation)

DocumentationSection
└── partOf → DocumentationFile (many-to-one: multiple sections per file)
```

## Data Format

**Storage Format**: 
- Test files: Dart files (`.dart`) in `test/` directory
- Coverage data: LCOV format or HTML reports
- Static analysis issues: Resolved in source code (`.dart` files)
- Performance benchmarks: Markdown files (`.md`) in `docs/performance/`
- Documentation: Markdown files (`.md`)

**Serialization**: 
- Tests: Dart code
- Coverage: LCOV format (text) or HTML
- Benchmarks: Markdown tables or structured text
- Documentation: Markdown

## Notes

- This feature doesn't introduce new runtime data structures
- Entities represent work products (tests, documentation, metrics) rather than application data
- Test coverage and benchmarks are measurements, not stored data
- Documentation is versioned in git alongside code
