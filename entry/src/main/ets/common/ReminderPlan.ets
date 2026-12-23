import { ReminderPlan } from '../model/Medicine';
import { ReminderSettings } from '../model/ReminderSettings';

const EXPIRY_DUPLICATE_GUARD_MINUTES = 5;

export function buildReminderPlan(expiryDay: number, today: number, settings: ReminderSettings,
  nowMinutes: number, firstReminded: boolean): ReminderPlan {
  const diff = expiryDay - today;
  if (diff < 0) {
    return {
      first: false,
      firstImmediate: false,
      expiry: false
    };
  }
  const first = !firstReminded;
  const firstImmediate = first && diff <= settings.advanceDays;
  let expiry = true;
  if (diff === 0) {
    const scheduledMinutes = settings.hour * 60 + settings.minute;
    if (firstImmediate) {
      if (scheduledMinutes <= nowMinutes + EXPIRY_DUPLICATE_GUARD_MINUTES) {
        expiry = false;
      }
    } else if (scheduledMinutes <= nowMinutes + 1) {
      expiry = false;
    }
  }
  return {
    first: first,
    firstImmediate: firstImmediate,
    expiry: expiry
  };
}

export function isFirstReminderDue(expiryDay: number, today: number, settings: ReminderSettings,
  nowMinutes: number): boolean {
  const dueDay = expiryDay - settings.advanceDays;
  if (today > dueDay) {
    return true;
  }
  if (today < dueDay) {
    return false;
  }
  return nowMinutes >= settings.hour * 60 + settings.minute;
}
