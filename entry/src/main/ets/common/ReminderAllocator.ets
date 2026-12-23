import { Medicine } from '../model/Medicine';
import { ReminderSettings } from '../model/ReminderSettings';
import { buildReminderPlan } from './ReminderPlan';

export class ReminderSlot {
  medicineId: number = 0;
  isFirst: boolean = false;
  targetDay: number = 0;

  constructor(medicineId: number, isFirst: boolean, targetDay: number) {
    this.medicineId = medicineId;
    this.isFirst = isFirst;
    this.targetDay = targetDay;
  }
}

export function allocateReminderSlots(medicines: Medicine[], today: number, settings: ReminderSettings,
  nowMinutes: number, maxCount: number): ReminderSlot[] {
  const slots: ReminderSlot[] = [];
  for (const m of medicines) {
    const plan = buildReminderPlan(m.expiryDay, today, settings, nowMinutes, m.firstReminded);
    if (plan.first && !plan.firstImmediate) {
      slots.push(new ReminderSlot(m.id, true, m.expiryDay - settings.advanceDays));
    }
    if (plan.expiry) {
      slots.push(new ReminderSlot(m.id, false, m.expiryDay));
    }
  }

  slots.sort((a: ReminderSlot, b: ReminderSlot) => {
    if (a.targetDay !== b.targetDay) {
      return a.targetDay - b.targetDay;
    }
    if (a.isFirst !== b.isFirst) {
      return a.isFirst ? 1 : -1;
    }
    return a.medicineId - b.medicineId;
  });
  return slots.slice(0, maxCount);
}
