// functions/src/announcements/rate-limiter.ts
// 24-hour rate limit enforcement for announcements (014 — T005)

import { Firestore } from "firebase-admin/firestore";

const ANNOUNCEMENTS_COLLECTION = "announcements";
const RATE_LIMIT_WINDOW_MS = 24 * 60 * 60 * 1000; // 24 hours

// Set to true to bypass the 24h rate limit during testing.
// MUST be false before production deployment.
const RATE_LIMIT_DISABLED_FOR_TESTING = true;

/**
 * Checks whether a broadcast was already dispatched within the last 24 hours.
 *
 * @returns `true` if rate-limited (block), `false` if safe to proceed.
 */
export async function checkRateLimit(db: Firestore): Promise<boolean> {
  if (RATE_LIMIT_DISABLED_FOR_TESTING) return false;

  const cutoff = new Date(Date.now() - RATE_LIMIT_WINDOW_MS);

  const snapshot = await db
    .collection(ANNOUNCEMENTS_COLLECTION)
    .where("status", "==", "dispatched")
    .where("createdAt", ">=", cutoff)
    .limit(1)
    .get();

  return !snapshot.empty;
}
