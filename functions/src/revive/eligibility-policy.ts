import {loadReviveConfig} from "./config";
import type {NotificationDeliveryRecord} from "./types";

export function isReviveEligible(record: NotificationDeliveryRecord): boolean {
  const config = loadReviveConfig();
  if (config.criticalCategories.includes(record.category) || record.priority === "critical") {
    return true;
  }
  return config.eligibleCategories.includes(record.category);
}
