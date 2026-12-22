import { ReminderPlan } from '../model/Medicine';
import { diffDays } from './DateUtils';

export function buildReminderPlan(expiryDay: number, today?: number): ReminderPlan {
  const diff = diffDays(expiryDay, today);
  return {
    t7: diff >= 7,
    t0: diff >= 0
  };
}
