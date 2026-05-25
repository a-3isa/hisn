# Quickstart: Admin Announcement Notifications (014)

**Branch**: `014-admin-announcements` | **Date**: 2026-04-14

This guide covers how to verify the feature end-to-end after implementation.

---

## Prerequisites

- Firebase project `hisn-5b20c` access (Firebase Console login)
- A test device (Android or iOS) with the Hisn app installed and notification permissions granted
- Cloud Functions deployed (or Firebase Emulator running locally)

---

## Step 1: Verify Flutter Subscribes to Announcements Topic

1. Build and run the app on a test device.
2. Check the debug console for:
   ```
   [FirebaseService] Subscribed to announcements topic (attempt 1)
   ```
3. Confirm both `health_check` and `announcements` topic subscriptions succeed.

---

## Step 2: Send a Test Announcement (Firebase Console)

1. Open [Firebase Console](https://console.firebase.google.com) → Project `hisn-5b20c`
2. Navigate to **Firestore Database** → Collection `announcements`
3. Click **Add document** (auto-generate ID)
4. Add these fields:

   | Field | Type | Value |
   |-------|------|-------|
   | `type` | string | `review_request` |
   | `title` | string | `Test Announcement` |
   | `body` | string | `This is a test notification. Please ignore.` |

5. Click **Save**

---

## Step 3: Verify Function Triggered

1. In Firebase Console → **Functions** → **Logs**, confirm log entries appear:
   ```
   [announcements] Processing announcement <docId>
   [announcements] Rate limit check passed
   [announcements] FCM message sent: <messageId>
   [announcements] Announcement <docId> dispatched successfully
   ```
2. Back in Firestore → `announcements/<docId>`, confirm the document now has:
   - `status: "dispatched"`
   - `fcmMessageId: "<some-id>"`
   - `createdAt` and `processedAt` timestamps

---

## Step 4: Verify Notification Received on Device

1. With the app in the **background** on your test device, confirm a push notification appears with title `Test Announcement` and the correct body.
2. Tap the notification → confirm the app opens to the **home screen** (no deep link was set).

> **FR-005 Note**: FCM topic messaging inherently satisfies FR-005 (graceful handling of invalid/expired tokens). The `send()` call targets the `announcements` topic, not individual device tokens — FCM silently handles stale subscriptions. No explicit token cleanup is required.

---

## Step 5: Verify Deep Link (Optional)

1. Add a new announcement document with `deepLink: "https://play.google.com/store/apps/details?id=com.ahmed.hisn"`.
2. Receive the notification on the device.
3. Tap it → confirm the app routes to the Play Store listing (or handles the link appropriately).

---

## Step 6: Verify Rate Limiting

1. Immediately after Step 2 (within 24 hours), add another document to `announcements`:
   ```
   type: general
   title: Second Test
   body: This should be rate-limited.
   ```
2. In Firestore, confirm the new document gets:
   - `status: "rejected"`
   - `rateLimitExceeded: true`
3. Confirm **no notification was delivered** on the test device.

---

## Step 7: Verify Validation Rejection

1. Add a document with an empty `body` field (empty string `""`).
2. Confirm the document gets:
   - `status: "rejected"`
   - `validationError: "emptyBody"`
3. Confirm no notification delivered.

---

## Acceptance Checklist

- [ ] App subscribes to `announcements` topic on startup
- [ ] Writing a valid document to `announcements` triggers the Cloud Function
- [ ] Notification delivered to all subscribed devices within 2 minutes
- [ ] Document `status` updated to `"dispatched"` after successful send
- [ ] Second announcement within 24h is rejected with `rateLimitExceeded: true`
- [ ] Document with empty title/body rejected with `validationError`
- [ ] Tapping notification with deep link routes to correct destination
- [ ] Tapping notification without deep link opens app home screen
- [ ] Function logs each attempt (success and failure)
- [ ] No notification delivered for rejected documents

---

## Follow-On: iOS Notification Categories

> **C3 Note**: Android notification channels are configured via `channelId` in the FCM message (T011), but iOS has no equivalent `UNNotificationCategory` setup in this feature scope. iOS notifications will display correctly but without type-specific category grouping. To add iOS category support, register `UNNotificationCategory` entries for `review_request`, `event`, and `general` in `AppDelegate.swift` during a future Polish phase.
