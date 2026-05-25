# Implementation Plan: Admin Announcement Notifications

**Branch**: `014-admin-announcements` | **Date**: 2026-04-14 | **Spec**: [spec.md](spec.md)  
**Input**: Feature specification from `/specs/014-admin-announcements/spec.md`

---

## Summary

Enable the app owner to broadcast push notifications to all users by writing a Firestore document from the Firebase Console. A Cloud Function triggers on document creation, validates input, enforces a 24-hour rate limit, and sends an FCM topic message to the `announcements` topic. The Flutter app subscribes to this topic at startup (alongside the existing `health_check` topic) and handles notification taps including optional deep links.

---

## Technical Context

**Language/Version**: TypeScript (Node 20) for Cloud Functions; Dart/Flutter 3.13+ for mobile  
**Primary Dependencies**: `firebase-admin` v12 (existing), `firebase-functions` v4.5 (existing), `firebase_messaging` Flutter SDK (existing)  
**Storage**: Firestore — `announcements` collection (new); no schema changes to existing collections  
**Testing**: Firebase Emulator Suite (Functions + Firestore) for function; Flutter test harness for topic subscription  
**Target Platform**: Android + iOS (both receive `announcements` topic notifications)  
**Performance Goals**: FCM topic send completes in < 3 seconds; notification delivered to subscribed devices within 2 minutes  
**Constraints**: Max 1 broadcast per 24 hours; no individual token management; no new npm dependencies  
**Scale/Scope**: Single-admin, unlimited subscribers via FCM topic (Firebase handles scale)

---

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### §I — Specification-First Delivery ✅
- `spec.md`, `plan.md` exist; `tasks.md` will be created by `/speckit.tasks`.
- All functional requirements are testable (FR-001 through FR-010).
- User stories are independently implementable (P1: broadcast; P2: types; P3: logging).

### §II — Reliability and Safety for Background Recovery ✅
- Trigger condition: Firestore `onDocumentCreated`
- Idempotency: status field checked before processing; `"processing"` written atomically first
- Terminal failure: `status: "failed"` written with error message; no retry loop (Firestore trigger retry is the platform's responsibility)
- Rate limit: 24-hour window checked before dispatch; rejected documents are marked, not silently dropped

### §III — Security and Operator Control ✅
- Firestore Security Rules deny all client SDK writes to `announcements` collection
- Admin writes via Firebase Console (Admin SDK) which bypasses rules by design — this is the authorized path
- Every broadcast attempt produces an auditable Firestore document with outcome, timestamp, and FCM message ID

### §IV — Observability and Measurable Outcomes ✅
- Function logs: processing start, rate limit result, validation result, FCM send result, final status
- Firestore document is the structured record of each dispatch (timestamp, fcmMessageId, status)
- Success criteria SC-001 through SC-004 are directly verifiable from Firestore documents + FCM Console

### §V — Cross-Platform Consistency ✅
- Both Android and iOS receive `announcements` topic subscription in `firebase_service.dart`
- iOS: `apns-priority: "10"` + `apns-push-type: "alert"` ensures display on locked screen
- Android: `priority: "high"` ensures foreground delivery
- Deep link handling verified for both platforms via existing `MethodChannel` infrastructure
- Platform deviations documented in data-model.md (FCM message schema section)

### Additional Constraints ✅
- No new external dependencies (reuses existing `firebase-admin`, `firebase-functions`)
- Integration model: Flutter app + Firebase Functions (matches existing architecture)
- No backward-compatibility breaks: existing topics and functions are untouched

---

## Project Structure

### Documentation (this feature)

```text
specs/014-admin-announcements/
├── plan.md                                       ← This file
├── research.md                                   ← Phase 0 output ✅
├── data-model.md                                 ← Phase 1 output ✅
├── quickstart.md                                 ← Phase 1 output ✅
├── contracts/
│   └── firestore-announcement-document.md        ← Phase 1 output ✅
└── tasks.md                                      ← Phase 2 output (via /speckit.tasks)
```

### Source Code Changes

```text
functions/src/
├── announcements/                  ← NEW module
│   ├── types.ts                    ← AnnouncementDoc type, status enum, validation types
│   ├── validator.ts                ← validateAnnouncementDoc() — checks type/title/body
│   ├── rate-limiter.ts             ← checkRateLimit() — queries last 24h dispatched docs
│   └── dispatcher.ts               ← sendAnnouncementToTopic() — FCM topic send
└── index.ts                        ← MODIFIED: export new sendAnnouncement function

lib/services/
└── firebase_service.dart           ← MODIFIED: subscribe to 'announcements' topic alongside 'health_check'

lib/main.dart                       ← MODIFIED: handle 'deepLink' in FCM onMessageOpenedApp data
```

**Structure Decision**: Mobile + Firebase Functions (Option 3). No frontend web app involved. The admin interface is entirely the Firebase Console.

---

## Complexity Tracking

No constitution violations. Standard pattern reuse throughout.

---

## Phase 0: Research Summary

→ See [research.md](research.md) for full findings.

**Key resolved decisions**:
| Unknown | Resolution |
|---------|-----------|
| Delivery mechanism | FCM topic `announcements` (not individual tokens) |
| Trigger mechanism | Firestore `onDocumentCreated` |
| Idempotency | `status: "processing"` written first; early-exit if already set |
| Rate limit | Query `announcements` for `status == "dispatched"` in last 24h |
| Deep link handling | `data.deepLink` field in FCM payload; intercepted in `onMessageOpenedApp` |
| Flutter subscription | Extend existing `_setupFCMInBackground()` to subscribe to both topics |

---

## Phase 1: Design Summary

→ See [data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md)

### Firestore `announcements/{id}` Document

Admin-supplied fields: `type`, `title`, `body`, `deepLink?`  
Function-written fields: `status`, `createdAt`, `processedAt`, `fcmMessageId?`, `rateLimitExceeded?`, `validationError?`, `error?`

### FCM Topic Message

Sent to topic `announcements`. Contains `notification` block (for OS display) + `data` block (for deep link routing). See [data-model.md](data-model.md) for full schema.

### Security Rules Addition

```
match /announcements/{announcementId} {
  allow read: if false;
  allow write: if false;
}
```

### Flutter Changes

1. `firebase_service.dart`: Add `announcements` to topic subscription alongside `health_check`
2. `main.dart`: In `FirebaseMessaging.instance.getInitialMessage()` and `FirebaseMessaging.onMessageOpenedApp` handlers, check `message.data['deepLink']` and route accordingly

---

## Implementation Sequence (for /speckit.tasks)

Tasks should be generated in this order:

1. **Functions — Types & Validator** (`functions/src/announcements/types.ts`, `validator.ts`)
2. **Functions — Rate Limiter** (`functions/src/announcements/rate-limiter.ts`)
3. **Functions — Dispatcher** (`functions/src/announcements/dispatcher.ts`)
4. **Functions — Cloud Function export** (`functions/src/announcements/index.ts`, update `functions/src/index.ts`)
5. **Firestore — Security Rules** (add `announcements` deny-all rule)
6. **Flutter — Topic Subscription** (`lib/services/firebase_service.dart`)
7. **Flutter — Deep Link Handling** (`lib/main.dart`)
8. **Deploy & Verify** (deploy functions, run quickstart verification steps)
