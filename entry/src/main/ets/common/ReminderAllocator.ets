import { Medicine } from '../model/Medicine';
import { buildReminderPlan } from './ReminderPlan';

export class ReminderSlot {
  medicineId: number = 0;
  isT7: boolean = false;
  targetDay: number = 0;

  constructor(medicineId: number, isT7: boolean, targetDay: number) {
    this.medicineId = medicineId;
    this.isT7 = isT7;
    this.targetDay = targetDay;
  }
}

export function allocateReminderSlots(medicines: Medicine[], today: number, maxCount: number): ReminderSlot[] {
  const urgentT0: ReminderSlot[] = [];
  const t7Slots: ReminderSlot[] = [];
  const normalT0: ReminderSlot[] = [];

  for (const m of medicines) {
    const plan = buildReminderPlan(m.expiryDay, today);
    if (plan.t7) {
      t7Slots.push(new ReminderSlot(m.id, true, m.expiryDay - 7));
      if (plan.t0) {
        normalT0.push(new ReminderSlot(m.id, false, m.expiryDay));
      }
    } else if (plan.t0) {
      urgentT0.push(new ReminderSlot(m.id, false, m.expiryDay));
    }
  }

  const byTargetDay = (a: ReminderSlot, b: ReminderSlot): number => {
    if (a.targetDay !== b.targetDay) {
      return a.targetDay - b.targetDay;
    }
    return a.medicineId - b.medicineId;
  };

  urgentT0.sort(byTargetDay);
  t7Slots.sort(byTargetDay);
  normalT0.sort(byTargetDay);

  const ordered = urgentT0.concat(t7Slots).concat(normalT0);
  return ordered.slice(0, maxCount);
}
