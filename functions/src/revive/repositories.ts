import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import {loadReviveConfig} from "./config";
import type {
  DeliveryAttempt,
  DeliveryListQuery,
  DeliveryListResult,
  NotificationDeliveryRecord,
  RecoveryIncident,
  ReplayJob,
  ReplaySelection,
  RecipientEndpoint,
  SignalType,
  SloAggregation,
} from "./types";

export interface AuditEventRecord {
  event_id: string;
  event_type: string;
  created_at: FirebaseFirestore.Timestamp;
  payload: Record<string, unknown>;
}

export class ReviveRepository {
  private readonly db = admin.firestore();
  private readonly config = loadReviveConfig();
  private readonly incidentsRef = this.db.collection(this.config.incidentsCollection);
  private readonly deliveriesRef = this.db.collection(this.config.deliveriesCollection);
  private readonly attemptsRef = this.db.collection(this.config.attemptsCollection);
  private readonly replayJobsRef = this.db.collection(this.config.replayJobsCollection);
  private readonly recipientEndpointsRef = this.db.collection(
    this.config.recipientEndpointsCollection,
  );
  private readonly auditEventsRef = this.db.collection(this.config.auditEventsCollection);
  private readonly sloReportsRef = this.db.collection(this.config.sloReportsCollection);

  newId(collection: "incident" | "delivery" | "attempt" | "replay" | "audit"): string {
    switch (collection) {
    case "incident":
      return this.incidentsRef.doc().id;
    case "delivery":
      return this.deliveriesRef.doc().id;
    case "attempt":
      return this.attemptsRef.doc().id;
    case "replay":
      return this.replayJobsRef.doc().id;
    case "audit":
      return this.auditEventsRef.doc().id;
    default:
      return this.db.collection("revive_misc").doc().id;
    }
  }

  async saveIncident(incident: RecoveryIncident): Promise<void> {
    await this.incidentsRef.doc(incident.incident_id).set(incident, {merge: true});
  }

  async listIncidentsWithinWindow(
    start: FirebaseFirestore.Timestamp,
    end: FirebaseFirestore.Timestamp,
  ): Promise<RecoveryIncident[]> {
    const snapshot = await this.incidentsRef
      .where("started_at", ">=", start)
      .where("started_at", "<", end)
      .orderBy("started_at", "asc")
      .limit(20000)
      .get();
    return snapshot.docs.map((doc) => doc.data() as RecoveryIncident);
  }

  async getIncident(incidentId: string): Promise<RecoveryIncident | null> {
    const snapshot = await this.incidentsRef.doc(incidentId).get();
    if (!snapshot.exists) {
      return null;
    }
    return snapshot.data() as RecoveryIncident;
  }

  async findOpenIncidentBySignal(signalType: SignalType): Promise<RecoveryIncident | null> {
    const snapshot = await this.incidentsRef
      .where("status", "in", ["detecting", "active", "stabilizing"])
      .where("trigger_sources", "array-contains", signalType)
      .orderBy("updated_at", "desc")
      .limit(1)
      .get();

    if (snapshot.empty) {
      return null;
    }
    return snapshot.docs[0].data() as RecoveryIncident;
  }

  async listOpenIncidents(limit = 100): Promise<RecoveryIncident[]> {
    const snapshot = await this.incidentsRef
      .where("status", "in", ["detecting", "active", "stabilizing"])
      .orderBy("updated_at", "desc")
      .limit(limit)
      .get();
    return snapshot.docs.map((doc) => doc.data() as RecoveryIncident);
  }

  async saveDeliveryRecord(record: NotificationDeliveryRecord): Promise<void> {
    await this.deliveriesRef.doc(record.delivery_record_id).set(record, {merge: true});
  }

  async getDeliveryRecord(deliveryRecordId: string): Promise<NotificationDeliveryRecord | null> {
    const snapshot = await this.deliveriesRef.doc(deliveryRecordId).get();
    if (!snapshot.exists) {
      return null;
    }
    return snapshot.data() as NotificationDeliveryRecord;
  }

  async findDeliveryByIdempotencyKey(
    idempotencyKey: string,
  ): Promise<NotificationDeliveryRecord | null> {
    const snapshot = await this.deliveriesRef
      .where("idempotency_key", "==", idempotencyKey)
      .limit(1)
      .get();
    if (snapshot.empty) {
      return null;
    }
    return snapshot.docs[0].data() as NotificationDeliveryRecord;
  }

  async findDeliveredRecord(
    notificationId: string,
    recipientId: string,
  ): Promise<NotificationDeliveryRecord | null> {
    const snapshot = await this.deliveriesRef
      .where("notification_id", "==", notificationId)
      .where("recipient_id", "==", recipientId)
      .where("state", "==", "delivered")
      .limit(1)
      .get();
    if (snapshot.empty) {
      return null;
    }
    return snapshot.docs[0].data() as NotificationDeliveryRecord;
  }

  async listIncidentDeliveries(
    incidentId: string,
    query: DeliveryListQuery = {},
  ): Promise<DeliveryListResult> {
    const requestedPageSize = query.pageSize || 100;
    const pageSize = Math.max(1, Math.min(requestedPageSize, 500));

    let firestoreQuery: FirebaseFirestore.Query = this.deliveriesRef
      .where("incident_id", "==", incidentId)
      .orderBy("updated_at", "desc")
      .limit(pageSize + 1);

    if (query.state) {
      firestoreQuery = firestoreQuery.where("state", "==", query.state);
    }

    if (query.pageToken) {
      const tokenSnapshot = await this.deliveriesRef.doc(query.pageToken).get();
      if (tokenSnapshot.exists) {
        firestoreQuery = firestoreQuery.startAfter(tokenSnapshot);
      }
    }

    const snapshot = await firestoreQuery.get();
    const docs = snapshot.docs.slice(0, pageSize);
    const items = docs.map((doc) => doc.data() as NotificationDeliveryRecord);
    const nextPageToken =
      snapshot.docs.length > pageSize && docs.length > 0 ? docs[docs.length - 1].id : null;
    return {items, nextPageToken};
  }

  async listIncidentBacklog(
    incidentId: string,
    maxItems: number,
  ): Promise<NotificationDeliveryRecord[]> {
    const snapshot = await this.deliveriesRef
      .where("incident_id", "==", incidentId)
      .where("state", "in", ["queued", "recovering", "failed"])
      .orderBy("updated_at", "asc")
      .limit(maxItems)
      .get();
    return snapshot.docs.map((doc) => doc.data() as NotificationDeliveryRecord);
  }

  async listAllIncidentDeliveries(
    incidentId: string,
    maxItems = 10000,
  ): Promise<NotificationDeliveryRecord[]> {
    const snapshot = await this.deliveriesRef
      .where("incident_id", "==", incidentId)
      .orderBy("updated_at", "asc")
      .limit(maxItems)
      .get();
    return snapshot.docs.map((doc) => doc.data() as NotificationDeliveryRecord);
  }

  async countIncidentDeliveries(
    incidentId: string,
    state?: "queued" | "recovering" | "delivered" | "failed" | "expired",
  ): Promise<number> {
    let query: FirebaseFirestore.Query = this.deliveriesRef.where("incident_id", "==", incidentId);
    if (state) {
      query = query.where("state", "==", state);
    }
    const snapshot = await query.count().get();
    return snapshot.data().count;
  }

  async listReplayCandidates(
    selection: ReplaySelection,
    incidentId?: string,
  ): Promise<NotificationDeliveryRecord[]> {
    const maxRecipients = Math.max(1, Math.min(selection.maxRecipients || 5000, 5000));
    const states = selection.states.length > 0 ? selection.states : ["failed"];

    let query: FirebaseFirestore.Query = this.deliveriesRef
      .where("state", "in", states)
      .orderBy("updated_at", "desc");

    if (incidentId) {
      query = query.where("incident_id", "==", incidentId);
    }

    if (selection.onlyUnexpired !== false) {
      query = query.where("valid_until", ">", Timestamp.now());
    }

    const snapshot = await query.limit(maxRecipients * 2).get();
    let records = snapshot.docs.map((doc) => doc.data() as NotificationDeliveryRecord);

    if (selection.categories && selection.categories.length > 0) {
      const categorySet = new Set(selection.categories);
      records = records.filter((item) => categorySet.has(item.category));
    }

    if (selection.recipientIds && selection.recipientIds.length > 0) {
      const recipientSet = new Set(selection.recipientIds);
      records = records.filter((item) => recipientSet.has(item.recipient_id));
    }

    return records.slice(0, maxRecipients);
  }

  async saveAttempt(attempt: DeliveryAttempt): Promise<void> {
    await this.attemptsRef.doc(attempt.attempt_id).set(attempt, {merge: true});
  }

  async countAttemptsForDelivery(deliveryRecordId: string): Promise<number> {
    const snapshot = await this.attemptsRef
      .where("delivery_record_id", "==", deliveryRecordId)
      .count()
      .get();
    return snapshot.data().count;
  }

  async createReplayJob(job: ReplayJob): Promise<void> {
    await this.replayJobsRef.doc(job.replay_job_id).set(job, {merge: false});
  }

  async updateReplayJob(
    replayJobId: string,
    patch: Partial<ReplayJob>,
  ): Promise<ReplayJob | null> {
    await this.replayJobsRef.doc(replayJobId).set(patch, {merge: true});
    return this.getReplayJob(replayJobId);
  }

  async getReplayJob(replayJobId: string): Promise<ReplayJob | null> {
    const snapshot = await this.replayJobsRef.doc(replayJobId).get();
    if (!snapshot.exists) {
      return null;
    }
    return snapshot.data() as ReplayJob;
  }

  async getLatestActiveEndpoint(recipientId: string): Promise<RecipientEndpoint | null> {
    const snapshot = await this.recipientEndpointsRef
      .where("recipient_id", "==", recipientId)
      .where("endpoint_status", "==", "active")
      .orderBy("last_seen_at", "desc")
      .limit(1)
      .get();
    if (snapshot.empty) {
      return null;
    }
    return snapshot.docs[0].data() as RecipientEndpoint;
  }

  async writeAuditEvent(eventType: string, payload: Record<string, unknown>): Promise<void> {
    const eventId = this.newId("audit");
    const event: AuditEventRecord = {
      event_id: eventId,
      event_type: eventType,
      created_at: Timestamp.now(),
      payload,
    };
    await this.auditEventsRef.doc(eventId).set(event, {merge: false});
  }

  async listAuditEventsByType(
    eventType: string,
    start: FirebaseFirestore.Timestamp,
    end: FirebaseFirestore.Timestamp,
  ): Promise<AuditEventRecord[]> {
    const snapshot = await this.auditEventsRef
      .where("event_type", "==", eventType)
      .where("created_at", ">=", start)
      .where("created_at", "<", end)
      .orderBy("created_at", "asc")
      .limit(20000)
      .get();
    return snapshot.docs.map((doc) => doc.data() as AuditEventRecord);
  }

  async listDeliveriesWithinWindow(
    start: FirebaseFirestore.Timestamp,
    end: FirebaseFirestore.Timestamp,
  ): Promise<NotificationDeliveryRecord[]> {
    const snapshot = await this.deliveriesRef
      .where("created_at", ">=", start)
      .where("created_at", "<", end)
      .orderBy("created_at", "asc")
      .limit(50000)
      .get();
    return snapshot.docs.map((doc) => doc.data() as NotificationDeliveryRecord);
  }

  async saveSloReport(report: SloAggregation): Promise<void> {
    await this.sloReportsRef.doc(report.report_month).set(report, {merge: true});
  }
}
