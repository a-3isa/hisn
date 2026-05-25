// functions/src/announcements/validator.ts
// Input validation for announcement documents (014 — T004)

import {AnnouncementType} from "./types";

const VALID_TYPES: readonly AnnouncementType[] = [
  "review_request",
  "event",
  "general",
] as const;

export type ValidationResult =
  | {valid: true}
  | {valid: false; reason: string};

/**
 * Validates raw announcement document data before dispatch.
 *
 * Checks:
 * - `type` is one of the three valid values
 * - `title` is a non-empty string after trimming
 * - `body` is a non-empty string after trimming
 */
export function validateAnnouncementDoc(
  data: Record<string, unknown>
): ValidationResult {
  const rawType = data.type;
  if (
    typeof rawType !== "string" ||
    !VALID_TYPES.includes(rawType as AnnouncementType)
  ) {
    return {
      valid: false,
      reason: `invalidType: expected one of [${VALID_TYPES.join(", ")}], got "${String(rawType)}"`,
    };
  }

  const rawTitle = data.title;
  if (typeof rawTitle !== "string" || rawTitle.trim().length === 0) {
    return {valid: false, reason: "emptyTitle"};
  }

  const rawBody = data.body;
  if (typeof rawBody !== "string" || rawBody.trim().length === 0) {
    return {valid: false, reason: "emptyBody"};
  }

  return {valid: true};
}
