import { describe, it, expect } from '@ohos/hypium';
import { epochDayFromYmd } from '../main/ets/common/DateUtils';
import { buildReminderPlan } from '../main/ets/common/ReminderPlan';
import { allocateReminderSlots } from '../main/ets/common/ReminderAllocator';
import { Medicine } from '../main/ets/model/Medicine';

function makeMedicine(id: number, expiryDay: number): Medicine {
  const m = new Medicine();
  m.id = id;
  m.expiryDay = expiryDay;
  return m;
}

export default function reminderPlanTest() {
  describe('ReminderPlanTest', () => {
    it('plan_diff_100', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const plan = buildReminderPlan(epochDayFromYmd(2027, 4, 1), today);
      expect(plan.t7).assertTrue();
      expect(plan.t0).assertTrue();
    });
    it('plan_diff_7', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const plan = buildReminderPlan(epochDayFromYmd(2026, 12, 29), today);
      expect(plan.t7).assertTrue();
      expect(plan.t0).assertTrue();
    });
    it('plan_diff_6', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const plan = buildReminderPlan(epochDayFromYmd(2026, 12, 28), today);
      expect(plan.t7).assertFalse();
      expect(plan.t0).assertTrue();
    });
    it('plan_diff_0', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const plan = buildReminderPlan(today, today);
      expect(plan.t7).assertFalse();
      expect(plan.t0).assertTrue();
    });
    it('plan_expired', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const plan = buildReminderPlan(epochDayFromYmd(2026, 12, 21), today);
      expect(plan.t7).assertFalse();
      expect(plan.t0).assertFalse();
    });
    it('allocate_urgent_before_t7_and_cap_30', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const urgent = makeMedicine(1, epochDayFromYmd(2026, 12, 25));
      const later: Medicine[] = [];
      for (let i = 0; i < 16; i++) {
        later.push(makeMedicine(i + 2, epochDayFromYmd(2027, 1, 1) + i));
      }
      const slots = allocateReminderSlots([urgent].concat(later), today, 30);
      expect(slots.length).assertEqual(30);
      expect(slots[0].medicineId).assertEqual(1);
      expect(slots[0].isT7).assertFalse();
      expect(slots[1].isT7).assertTrue();
    });
    it('allocate_t7_before_normal_t0', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const a = makeMedicine(1, epochDayFromYmd(2027, 1, 1));
      const b = makeMedicine(2, epochDayFromYmd(2027, 1, 2));
      const slots = allocateReminderSlots([b, a], today, 3);
      expect(slots.length).assertEqual(3);
      expect(slots[0].medicineId).assertEqual(1);
      expect(slots[0].isT7).assertTrue();
      expect(slots[1].medicineId).assertEqual(2);
      expect(slots[1].isT7).assertTrue();
      expect(slots[2].medicineId).assertEqual(1);
      expect(slots[2].isT7).assertFalse();
    });
  });
}
