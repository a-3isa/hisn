# Contract: Firestore Announcement Document

**Type**: Admin → Cloud Function Interface  
**Collection**: `announcements`  
**Trigger**: `onDocumentCreated` Cloud Function  
**Date**: 2026-04-14

---

## Admin-Provided Fields (written via Firebase Console)

These are the fields the admin supplies when creating a document in the `announcements` collection.

```jsonc
{
  // REQUIRED. One of: "review_request" | "event" | "general"
  "type": "review_request",

  // REQUIRED. Non-empty string. Notification title visible to all users.
  "title": "Enjoying Hisn? 🌟",

  // REQUIRED. Non-empty string. Notification body visible to all users.
  "body": "If the app has been useful to you, please take a moment to leave a review. JazakAllahu Khayran!",

  // OPTIONAL. When provided, tapping the notification opens this URL/deep link.
  // When absent or empty string, tapping opens the app home screen.
  "deepLink": "https://play.google.com/store/apps/details?id=com.ahmed.hisn"
}
```

### Field Constraints

| Field | Type | Constraint | Rejection Reason |
|-------|------|------------|-----------------|
| `type` | string | Must be exactly `"review_request"`, `"event"`, or `"general"` | `"invalidType"` |
| `title` | string | Non-empty after trim | `"emptyTitle"` |
| `body` | string | Non-empty after trim | `"emptyBody"` |
| `deepLink` | string | Optional; if present, non-empty | `"emptyDeepLink"` |

---

## Function-Written Fields (set by Cloud Function, do not supply as admin)

The function writes these fields back onto the same document to record the outcome.

```jsonc
{
  // Set immediately when function starts processing (idempotency guard)
  "status": "processing",           // → "dispatched" | "rejected" | "failed"

  // Server timestamp set at processing start (authoritative for rate limiting)
  "createdAt": "<Firestore ServerTimestamp>",

  // Set when status = "dispatched"
  "fcmMessageId": "projects/hisn-5b20c/messages/...",

  // Set when status = "rejected" due to rate limit
  "rateLimitExceeded": true,

  // Set when status = "rejected" due to invalid input
  "validationError": "emptyTitle",

  // Set when status = "failed" (unexpected error)
  "error": "<error message string>",

  // Set when processing completes
  "processedAt": "<Firestore ServerTimestamp>"
}
```

---

## Example: Review Request Announcement

**Admin writes to Firebase Console → Firestore → `announcements/` → Add document:**

```jsonc
{
  "type": "review_request",
  "title": "Rate Hisn",
  "body": "If this app has helped you, please leave us a review on the App Store or Google Play.",
  "deepLink": "market://details?id=com.ahmed.hisn"
}
```

**After Cloud Function processes:**

```jsonc
{
  "type": "review_request",
  "title": "Rate Hisn",
  "body": "If this app has helped you, please leave us a review on the App Store or Google Play.",
  "deepLink": "market://details?id=com.ahmed.hisn",
  "status": "dispatched",
  "fcmMessageId": "projects/hisn-5b20c/messages/0:1234567890",
  "createdAt": "2026-04-14T10:30:00Z",
  "processedAt": "2026-04-14T10:30:01Z"
}
```

---

## Example: Rate-Limited Rejection

**Admin writes a second announcement within 24 hours:**

```jsonc
{
  "type": "general",
  "title": "Ramadan Mubarak",
  "body": "Wishing all our users a blessed Ramadan!"
}
```

**After Cloud Function processes:**

```jsonc
{
  "type": "general",
  "title": "Ramadan Mubarak",
  "body": "Wishing all our users a blessed Ramadan!",
  "status": "rejected",
  "rateLimitExceeded": true,
  "createdAt": "2026-04-14T11:00:00Z",
  "processedAt": "2026-04-14T11:00:01Z"
}
```

---

## Flutter App Side

The Flutter app does not write to this collection. It only subscribes to the `announcements` FCM topic at startup and handles incoming notifications.

**Incoming notification data fields** (from FCM `data` payload):

| Field | Type | Description |
|-------|------|-------------|
| `type` | string | `"review_request"` \| `"event"` \| `"general"` |
| `announcementId` | string | Firestore document ID of the announcement |
| `deepLink` | string | Deep link URL, or empty string if none |
