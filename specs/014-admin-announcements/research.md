# Research: Admin Announcement Notifications (014)

**Branch**: `014-admin-announcements` | **Date**: 2026-04-14

## Findings

### Decision 1: Delivery Mechanism — FCM Topic vs. Individual Tokens

**Decision**: Use FCM topic messaging (`announcements` topic), not individual token management.

**Rationale**: The app already uses FCM topic subscriptions for the `health_check` feature (`firebase_service.dart` → `subscribeToTopic('health_check')`). Using a topic for announcements is consistent with this pattern, requires no token storage in Firestore, scales automatically to all subscribers regardless of device count, and eliminates the need to batch-iterate tokens (which would require pagination for large user bases).

**Alternatives considered**:
- **Individual token fanout**: Requires storing FCM tokens per user in Firestore, batching sends in groups of 500 (FCM limit), and handling stale tokens explicitly. More complexity, same outcome.
- **Firebase In-App Messaging**: UI-only, not push; requires app to be open. Not suitable.

---

### Decision 2: Trigger Mechanism — Firestore `onDocumentCreated`

**Decision**: Cloud Function triggers on `onDocumentCreated` on the `announcements` Firestore collection.

**Rationale**: Directly follows the clarified admin workflow (Firebase Console → write document → function fires). The existing functions codebase (`functions/src/index.ts`) already uses `firebase-functions` v4.5 and `firebase-admin` v12 — both support Firestore triggers natively. No new dependencies needed.

**Alternatives considered**:
- **Callable HTTPS function**: Would require a client to call it with auth tokens; adds auth plumbing not needed here since Firebase Console admin access is sufficient.
- **Pub/Sub trigger**: Adds unnecessary indirection; Firestore trigger is direct and auditable (the document itself is the log).

---

### Decision 3: Idempotency Guard

**Decision**: Check the document's `status` field before dispatching. If already `dispatched` or `rejected`, return early without re-sending.

**Rationale**: Constitution §II requires notification delivery logic to enforce idempotency across retry/replay paths. Firestore triggers can fire more than once in rare cases (at-least-once delivery). Writing `status: 'processing'` as the first step (with a Firestore transaction check) prevents double-sends.

**Alternatives considered**:
- **Deduplication by document ID**: Simpler but doesn't protect against Firestore trigger retries on the same document.
- **Separate deduplication collection**: Overkill; status field on the document itself is sufficient.

---

### Decision 4: Rate Limit Implementation

**Decision**: Query `announcements` collection for any document with `status: 'dispatched'` and `createdAt` within the past 24 hours. If found, mark new document as `rejected` with `rateLimitExceeded: true`.

**Rationale**: Simple Firestore query, no additional counters or timestamps needed. The document creation time (`createdAt` set by the function, not the admin) is authoritative. This prevents accidental double-sends from the Firebase Console.

**Alternatives considered**:
- **Separate rate-limit counter document**: More atomic but adds complexity; given single-admin usage pattern, Firestore query is reliable enough.

---

### Decision 5: Flutter — Announcements Topic Subscription

**Decision**: Subscribe to `announcements` FCM topic during app startup alongside the existing `health_check` topic subscription in `firebase_service.dart`.

**Rationale**: The existing `_setupFCMInBackground()` method and `_subscribeToHealthCheckTopicWithRetry()` pattern can be extended to subscribe to both topics. Reuses all existing retry/connectivity logic.

**Alternatives considered**:
- **Separate subscription method per topic**: More maintainable but not needed for two topics; a shared topic list is cleaner.

---

### Decision 6: Deep Link Handling — Flutter Notification Tap

**Decision**: When a notification with a `deepLink` data field is tapped, use the existing `MethodChannel` navigation infrastructure (already present in `main.dart` `_setupMethodChannel`) to route the user. If no `deepLink` field, open home screen (default Flutter behavior).

**Rationale**: The app already has a navigation system via `MethodChannel` for handling notification taps (FCM `onMessageOpenedApp`). The announcement deep link can be passed as a `data` payload field in the FCM message and intercepted there.

---

### Existing Infrastructure Confirmed

| Component | Status | Location |
|-----------|--------|----------|
| Firebase Functions (TypeScript, Node 20) | Exists | `functions/src/index.ts` |
| firebase-admin v12 | Exists | `functions/package.json` |
| firebase-functions v4.5 | Exists | `functions/package.json` |
| FCM topic subscription (Flutter) | Exists | `lib/services/firebase_service.dart` |
| FCM foreground/background handlers | Exists | `lib/services/firebase_service.dart`, `lib/main.dart` |
| Notification tap navigation (MethodChannel) | Exists | `lib/main.dart` |
| Firebase project ID | Exists | `hisn-5b20c` |
| No FCM token storage in Firestore | Confirmed | No `fcmToken` anywhere in `lib/` |
