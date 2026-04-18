// functions/src/announcements/dispatcher.ts
// FCM topic dispatcher for announcements (014 — T006, T011)

import * as admin from "firebase-admin";
import {AnnouncementDoc} from "./types";

const ANNOUNCEMENTS_TOPIC = "announcements";

/**
 * Builds and sends an FCM message to the `announcements` topic.
 *
 * @returns The FCM message ID on success.
 */
export async function sendAnnouncementToTopic(
  announcement: AnnouncementDoc,
  docId: string
): Promise<string> {
  const message: admin.messaging.Message = {
    notification: {
      title: announcement.title,
      body: announcement.body,
    },
    data: {
      type: announcement.type,
      announcementId: docId,
      deepLink: announcement.deepLink || "",
    },
    topic: ANNOUNCEMENTS_TOPIC,
    android: {
      priority: "high",
      notification: {
        icon: "ic_notification_shield",
      },
    },
    apns: {
      headers: {
        "apns-push-type": "alert",
        "apns-priority": "10",
      },
    },
  };

  return admin.messaging().send(message);
}
