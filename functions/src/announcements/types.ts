// functions/src/announcements/types.ts
// Type definitions for announcement notifications (014)

/** Valid announcement categories */
export type AnnouncementType = "review_request" | "event" | "general";

/** Processing status of an announcement document */
export type AnnouncementStatus =
  | "processing"
  | "dispatched"
  | "rejected"
  | "failed";

/** Shape of an announcement Firestore document */
export interface AnnouncementDoc {
  type: AnnouncementType;
  title: string;
  body: string;
  deepLink?: string;
  status?: AnnouncementStatus;
  createdAt?: FirebaseFirestore.Timestamp;
  processedAt?: FirebaseFirestore.Timestamp;
  fcmMessageId?: string;
  rateLimitExceeded?: boolean;
  validationError?: string;
  error?: string;
  triggeredBy?: string;
}

export const VALID_ANNOUNCEMENT_TYPES: AnnouncementType[] = [
  "review_request",
  "event",
  "general",
];

export const ANNOUNCEMENTS_COLLECTION = "announcements";
export const ANNOUNCEMENTS_TOPIC = "announcements";
export const RATE_LIMIT_HOURS = 24;
