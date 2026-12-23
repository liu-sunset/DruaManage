export const MAX_AGENT_REMINDERS: number = 64;
// Expiry reminders use small IDs derived from medicineId. Keep a disjoint, explicit range for plans.
export const MEDICATION_NOTIFICATION_BASE: number = 1000000;
export const MEDICATION_NOTIFICATION_LIMIT: number = 2000000000;

export function medicationNotificationId(slotId: number): number {
  return MEDICATION_NOTIFICATION_BASE + slotId;
}

export function isMedicationNotificationId(notificationId: number): boolean {
  return notificationId >= MEDICATION_NOTIFICATION_BASE && notificationId < MEDICATION_NOTIFICATION_LIMIT;
}

export function isExpiryNotificationId(notificationId: number): boolean {
  return notificationId > 0 && notificationId < MEDICATION_NOTIFICATION_BASE;
}
