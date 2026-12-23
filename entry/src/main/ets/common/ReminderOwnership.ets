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

export function medicationPublishFailureMessage(errorCode: number, validCount: number,
  maxReminders: number): string {
  if (errorCode === 1700002 && validCount < maxReminders) {
    return '系统未开放代理提醒能力，用药提醒暂未生效。请确认通知权限，并开通代理提醒权益后重试。';
  }
  if (errorCode === 1700002) {
    return '系统代理提醒名额不足，用药提醒未全部生效，请减少提醒时间或重试。';
  }
  return '用药提醒发布失败，请检查通知权限后重试。';
}

export function countTrackedValidReminders(validIds: number[], trackedIds: number[]): number {
  let count = 0;
  for (const id of validIds) {
    if (id > 0 && trackedIds.includes(id)) {
      count++;
    }
  }
  return count;
}
