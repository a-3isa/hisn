# Data Model: Admin Announcement Notifications (014)

**Branch**: `014-admin-announcements` | **Date**: 2026-04-14

## Firestore Collections

### `announcements/{announcementId}`

The admin writes to this collection via the Firebase Console. The Cloud Function triggers on document creation.

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `type` | `string` | Yes | Announcement category: `"review_request"`, `"event"`, or `"general"` |
| `title` | `string` | Yes | Notification title shown to user (non-empty) |
| `body` | `string` | Yes | Notification body text (non-empty) |
| `deepLink` | `string` | No | Optional URL/path; when provided, tapping the notification navigates the user there |
| `createdAt` | `Timestamp` | Set by function | Server-set timestamp at processing time (authoritative for rate limiting) |
| `status` | `string` | Set by function | Processing outcome: `"processing"`, `"dispatched"`, `"rejected"`, `"failed"` |
| `fcmMessageId` | `string` | Set by function | FCM message ID returned on successful send |
| `rateLimitExceeded` | `boolean` | Set if rejected | `true` when rejected due to the 24-hour rate limit |
| `validationError` | `string` | Set if rejected | Human-readable reason when rejected due to invalid input |
| `error` | `string` | Set if failed | Error message when dispatch fails unexpectedly |
| `processedAt` | `Timestamp` | Set by function | Timestamp when the function completed processing |
| `triggeredBy` | `string` | Set by function | Actor identity for audit trail (default: `"admin"`); satisfies constitution §III |

**Status State Machine**:
```
[Admin writes doc] → status: unset
      ↓
[Function fires] → status: "processing", triggeredBy: "admin"  (idempotency guard written here)
      ↓
  [Validate]
    ↓ pass            ↓ fail
  [Rate check]     status: "rejected", validationError: "..."
    ↓ ok              ↓ exceeded
  [Send FCM]       status: "rejected", rateLimitExceeded: true
    ↓ success         ↓ error
  status:          status: "failed", error: "..."
  "dispatched"
```

**Validation Rules** (enforced by function, not Firestore rules):
- `type` must be one of: `review_request`, `event`, `general`
- `title` must be a non-empty string (after trimming whitespace)
- `body` must be a non-empty string (after trimming whitespace)
- `deepLink` if present must be a non-empty string

**Rate Limit Rule**:
- Query: any document in `announcements` with `status == "dispatched"` and `createdAt >= now - 24h`
- If any found → reject with `rateLimitExceeded: true`

---

## FCM Message Schema

Sent to topic `announcements` on successful validation and rate-limit check.

```json
{
  "notification": {
    "title": "<announcement.title>",
    "body": "<announcement.body>"
  },
  "data": {
    "type": "<announcement.type>",
    "announcementId": "<announcementId>",
    "deepLink": "<announcement.deepLink or empty string>"
  },
  "topic": "announcements",
  "android": {
    "priority": "high"
  },
  "apns": {
    "headers": {
      "apns-push-type": "alert",
      "apns-priority": "10"
    }
  }
}
```

**Notes**:
- `data.deepLink` is always included; empty string means "no deep link, open home screen".
- `notification` block is used (not `data`-only) so the OS displays the notification automatically, even when the app is in the background.
- `android.priority: "high"` ensures immediate delivery on Android.
- `apns-priority: "10"` ensures immediate delivery on iOS.

---

## Firestore Security Rules (new rule block)

```
// announcements collection: admin-write only via Admin SDK (Firebase Console)
// Client SDK access is denied to prevent unauthorized broadcasts
match /announcements/{announcementId} {
  allow read: if false;   // No client reads needed
  allow write: if false;  // All writes must come through Admin SDK (Firebase Console)
}
```

**Note**: Firebase Console uses the Admin SDK, which bypasses security rules. The `allow write: if false` rule prevents any client-side (Flutter app) write attempts.

---

## Flutter Topic Subscription

No new Firestore entities on the Flutter side. The app subscribes to the `announcements` FCM topic at startup (no stored state).

| Topic | Purpose |
|-------|---------|
| `health_check` | Existing — FCM service reliability revive |
| `announcements` | New — admin broadcast delivery channel |
