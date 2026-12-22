import { describe, it, expect } from '@ohos/hypium';
import { epochDayFromYmd } from '../main/ets/common/DateUtils';
import { buildReminderPlan } from '../main/ets/common/ReminderPlan';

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
  });
}
