// functions/src/announcements/index.ts
// Firestore-triggered Cloud Function for announcement broadcasts (014 — T007, T014, T015)

import {onDocumentCreated} from "firebase-functions/v2/firestore";
import * as admin from "firebase-admin";
import {AnnouncementDoc} from "./types";
import {validateAnnouncementDoc} from "./validator";
import {checkRateLimit} from "./rate-limiter";
import {sendAnnouncementToTopic} from "./dispatcher";

const FieldValue = admin.firestore.FieldValue;

/**
 * Triggered when a new document is created in the `announcements` collection.
 *
 * Orchestration:
 * 1. Read document data
 * 2. Write status:'processing' + idempotency guard
 * 3. Validate fields
 * 4. Check 24h rate limit
 * 5. Dispatch via FCM topic
 *
 * Every outcome path uses a single atomic update() call including
 * processedAt and triggeredBy (constitution §III auditability).
 */
export const sendAnnouncement = onDocumentCreated(
  "announcements/{announcementId}",
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) {
      console.error("[announcements] No data in event");
      return;
    }

    const docId = event.params.announcementId;
    const data = snapshot.data() as Record<string, unknown>;
    const docRef = snapshot.ref;

    // ── T014: Structured log — processing start ──
    console.log(`[announcements] processing ${docId}`);

    // ── Step 2: Idempotency guard ──
    if (data.status) {
      console.log(
        `[announcements] idempotency_skip ${docId} ` +
        `status=${String(data.status)}`
      );
      return;
    }

    await docRef.update({
      status: "processing",
      createdAt: FieldValue.serverTimestamp(),
      triggeredBy: "admin",
    });

    // ── Step 3: Validate ──
    const validation = validateAnnouncementDoc(data);
    if (!validation.valid) {
      const reason = validation.reason;
      console.error(
        `[announcements] validation_failed ${docId} reason=${reason}`
      );
      await docRef.update({
        status: "rejected",
        validationError: reason,
        processedAt: FieldValue.serverTimestamp(),
        triggeredBy: "admin",
      });
      return;
    }

    // ── Step 4: Rate limit ──
    const db = admin.firestore();
    const isLimited = await checkRateLimit(db);
    if (isLimited) {
      console.log(`[announcements] rate_limited ${docId}`);
      await docRef.update({
        status: "rejected",
        rateLimitExceeded: true,
        processedAt: FieldValue.serverTimestamp(),
        triggeredBy: "admin",
      });
      return;
    }

    // ── Step 5: Dispatch ──
    const announcement = data as unknown as AnnouncementDoc;
    try {
      const dispatchStart = Date.now();
      const fcmMessageId = await sendAnnouncementToTopic(announcement, docId);
      const dispatchMs = Date.now() - dispatchStart;

      console.log(
        `[announcements] dispatched ${docId} ` +
        `fcmMessageId=${fcmMessageId} dispatchMs=${dispatchMs}`
      );

      await docRef.update({
        status: "dispatched",
        fcmMessageId,
        processedAt: FieldValue.serverTimestamp(),
        triggeredBy: "admin",
      });
    } catch (error) {
      const errorMessage =
        error instanceof Error ? error.message : String(error);
      console.error(
        `[announcements] dispatch_failed ${docId} error=${errorMessage}`
      );

      await docRef.update({
        status: "failed",
        error: errorMessage,
        processedAt: FieldValue.serverTimestamp(),
        triggeredBy: "admin",
      });
    }
  }
);
