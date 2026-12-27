import { ReminderPlan } from '../model/Medicine';
import { ReminderSettings } from '../model/ReminderSettings';

const EXPIRY_DUPLICATE_GUARD_MINUTES = 5;
const IMMEDIATE_DELAY_MS = 5000;
const MS_PER_MINUTE = 60 * 1000;

export function immediateReminderTargetAt(now: number): number {
  const target = new Date(now + IMMEDIATE_DELAY_MS);
  target.setSeconds(0, 0);
  if (target.getTime() <= now) {
    target.setMinutes(target.getMinutes() + 1);
  }
  return target.getTime();
}

export enum FirstReminderAction {
  NONE = 0,
  KEEP = 1,
  SCHEDULE = 2,
  DELIVERED = 3,
  CLEAR = 4
}

export interface FirstReminderState {
  firstReminded: boolean;
  reminderId: number;
  dueAt: number;
  systemValid: boolean;
  systemDueAt: number;
  now: number;
  legacyDuePassed: boolean;
  planFirst: boolean;
}

export function decideFirstReminderAction(state: FirstReminderState): FirstReminderAction {
  if (state.firstReminded) {
    return state.reminderId > 0 || state.dueAt > 0 ? FirstReminderAction.CLEAR : FirstReminderAction.NONE;
  }
  // A valid system reminder is the source of truth for its own target time.
  const effectiveDueAt = state.systemValid && state.systemDueAt > 0 ? state.systemDueAt : state.dueAt;
  if (state.reminderId > 0) {
    if (state.systemValid) {
      if (effectiveDueAt > 0) {
        return state.now >= effectiveDueAt ? FirstReminderAction.DELIVERED : FirstReminderAction.KEEP;
      }
      return state.legacyDuePassed ? FirstReminderAction.DELIVERED : FirstReminderAction.KEEP;
    }
    if (effectiveDueAt > 0) {
      if (state.now >= effectiveDueAt) {
        return FirstReminderAction.DELIVERED;
      }
      return state.planFirst ? FirstReminderAction.SCHEDULE : FirstReminderAction.CLEAR;
    }
    if (state.legacyDuePassed) {
      return FirstReminderAction.DELIVERED;
    }
    return state.planFirst ? FirstReminderAction.SCHEDULE : FirstReminderAction.CLEAR;
  }
  if (state.planFirst) {
    return FirstReminderAction.SCHEDULE;
  }
  return state.dueAt > 0 ? FirstReminderAction.CLEAR : FirstReminderAction.NONE;
}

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
