# Data Model: In-App Store Review Prompt

**Feature**: 008-app-review-popup  
**Date**: 2025-02-21

## Entities

### 1. Main-app open count (persisted)

| Attribute   | Type   | Description |
|------------|--------|-------------|
| value      | int    | Number of times the main app (non-overlay) has been opened. Incremented on cold start (main-app path) and on each resume to foreground in the main app. |

- **Persistence**: Single integer in SharedPreferences (e.g. key `hesn_review_main_app_open_count`).
- **Validation**: Non-negative; never decremented except for tests/reset.
- **Lifecycle**: Initialized to 0 on first run; incremented before evaluating whether to show the prompt.

---

### 2. Review prompt state (persisted)

| Attribute       | Type   | Description |
|----------------|--------|-------------|
| status         | enum   | One of: `never_prompted`, `dismissed`, `accepted`. |
| last_dismissed_at_count | int (optional) | When status is `dismissed`, the main-app open count at which the user last dismissed. Used to compute next show at `last_dismissed_at_count + 4`. |

- **Persistence**: Two keys in SharedPreferences (e.g. `hesn_review_prompt_status` string, `hesn_review_prompt_last_dismissed_count` int), or a single JSON/serialized value.
- **State transitions**:
  - `never_prompted` → user sees prompt on 4th open; on dismiss → `dismissed` (with last_dismissed_at_count = 4); on accept (store opened) → `accepted`.
  - `dismissed` → next prompt at last_dismissed_at_count + 4; on dismiss again → `dismissed` (update last_dismissed_at_count to current count); on accept → `accepted`.
  - `accepted` → terminal; prompt never shown again.
- **Validation**: If status is `dismissed`, last_dismissed_at_count must be set and used for next eligibility check.

---

## Eligibility rule (derived)

- **Show prompt** when:
  - status is `never_prompted` and open count == 4, OR
  - status is `dismissed` and open count == last_dismissed_at_count + 4 (and then 8, 12, 16, …).
- **Do not show** when: status is `accepted`, or open count &lt; 4, or (status == `dismissed` and open count &lt; last_dismissed_at_count + 4).

---

## Storage keys (contract)

See `contracts/review-prompt-state.yaml` for the key names and value schemas used by StorageService.
