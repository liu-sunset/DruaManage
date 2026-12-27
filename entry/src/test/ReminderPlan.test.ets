import { describe, it, expect } from '@ohos/hypium';
import { epochDayFromYmd } from '../main/ets/common/DateUtils';
import {
  buildReminderPlan,
  decideFirstReminderAction,
  FirstReminderAction,
  immediateReminderTargetAt,
  isFirstReminderDue
} from '../main/ets/common/ReminderPlan';
import { allocateReminderSlots } from '../main/ets/common/ReminderAllocator';
import { Medicine } from '../main/ets/model/Medicine';
import { ReminderSettings, normalizeReminderSettings } from '../main/ets/model/ReminderSettings';

function makeMedicine(id: number, expiryDay: number): Medicine {
  const m = new Medicine();
  m.id = id;
  m.expiryDay = expiryDay;
  return m;
}

function defaults(): ReminderSettings {
  return new ReminderSettings(7, 9, 0);
}

export default function reminderPlanTest() {
  describe('ReminderPlanTest', () => {
    it('plan_far_future_schedules_first_and_expiry', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const plan = buildReminderPlan(epochDayFromYmd(2027, 4, 1), today, defaults(), 8 * 60, false);
      expect(plan.first).assertTrue();
      expect(plan.firstImmediate).assertFalse();
      expect(plan.expiry).assertTrue();
    });
    it('plan_in_window_boundary_6_7', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const day7 = buildReminderPlan(epochDayFromYmd(2026, 12, 29), today, defaults(), 8 * 60, false);
      expect(day7.first).assertTrue();
      expect(day7.firstImmediate).assertTrue();
      expect(day7.expiry).assertTrue();
      const day6 = buildReminderPlan(epochDayFromYmd(2026, 12, 28), today, defaults(), 8 * 60, false);
      expect(day6.firstImmediate).assertTrue();
    });
    it('plan_expiry_today_before_and_after_time', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const before = buildReminderPlan(today, today, defaults(), 8 * 60, false);
      expect(before.firstImmediate).assertTrue();
      expect(before.expiry).assertTrue();
      const near = buildReminderPlan(today, today, defaults(), 8 * 60 + 56, false);
      expect(near.firstImmediate).assertTrue();
      expect(near.expiry).assertFalse();
      const after = buildReminderPlan(today, today, defaults(), 10 * 60, false);
      expect(after.firstImmediate).assertTrue();
      expect(after.expiry).assertFalse();
    });
    it('plan_expired_has_no_schedule', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const plan = buildReminderPlan(epochDayFromYmd(2026, 12, 21), today, defaults(), 8 * 60, false);
      expect(plan.first).assertFalse();
      expect(plan.firstImmediate).assertFalse();
      expect(plan.expiry).assertFalse();
    });
    it('immediate_target_uses_next_minute_boundary', 0, () => {
      const nowCases: number[] = [
        new Date(2026, 11, 27, 12, 7, 10, 250).getTime(),
        new Date(2026, 11, 27, 12, 7, 56, 500).getTime(),
        new Date(2026, 11, 27, 12, 7, 0, 0).getTime(),
        new Date(2026, 11, 27, 23, 59, 58, 900).getTime()
      ];
      for (const now of nowCases) {
        const target = immediateReminderTargetAt(now);
        const targetDate = new Date(target);
        expect(targetDate.getSeconds()).assertEqual(0);
        expect(targetDate.getMilliseconds()).assertEqual(0);
        expect(target > now).assertTrue();
        expect(target - now <= 60 * 1000).assertTrue();
      }
      expect(immediateReminderTargetAt(new Date(2026, 11, 27, 12, 7, 10, 250).getTime()))
        .assertEqual(new Date(2026, 11, 27, 12, 8, 0, 0).getTime());
      expect(immediateReminderTargetAt(new Date(2026, 11, 27, 23, 59, 58, 900).getTime()))
        .assertEqual(new Date(2026, 11, 28, 0, 0, 0, 0).getTime());
    });
    it('plan_first_already_reminded_keeps_expiry_only', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const plan = buildReminderPlan(epochDayFromYmd(2026, 12, 25), today, defaults(), 8 * 60, true);
      expect(plan.first).assertFalse();
      expect(plan.firstImmediate).assertFalse();
      expect(plan.expiry).assertTrue();
    });
    it('plan_custom_advance_days', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const plan = buildReminderPlan(epochDayFromYmd(2027, 1, 1), today,
        new ReminderSettings(14, 9, 0), 8 * 60, false);
      expect(plan.firstImmediate).assertTrue();
    });
    it('isFirstReminderDue_boundary', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const expiry = epochDayFromYmd(2026, 12, 29);
      expect(isFirstReminderDue(expiry, today, defaults(), 8 * 60 + 59)).assertFalse();
      expect(isFirstReminderDue(expiry, today, defaults(), 9 * 60)).assertTrue();
      expect(isFirstReminderDue(expiry, today + 1, defaults(), 0)).assertTrue();
    });
    it('allocate_includes_immediate_first_reminder', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const urgent = makeMedicine(1, epochDayFromYmd(2026, 12, 25));
      const slots = allocateReminderSlots([urgent], today, defaults(), 8 * 60, 30);
      expect(slots.length).assertEqual(2);
      expect(slots[0].medicineId).assertEqual(1);
      expect(slots[0].isFirst).assertTrue();
      expect(slots[1].isFirst).assertFalse();
    });
    it('allocate_caps_agent_reminders_at_30', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const later: Medicine[] = [];
      for (let i = 0; i < 16; i++) {
        later.push(makeMedicine(i + 1, epochDayFromYmd(2027, 1, 1) + i));
      }
      const slots = allocateReminderSlots(later, today, defaults(), 8 * 60, 30);
      expect(slots.length).assertEqual(30);
      expect(slots[0].medicineId).assertEqual(1);
      expect(slots[0].isFirst).assertTrue();
    });
    it('allocate_orders_by_target_day', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      const a = makeMedicine(1, epochDayFromYmd(2027, 1, 1));
      const b = makeMedicine(2, epochDayFromYmd(2027, 1, 2));
      const slots = allocateReminderSlots([b, a], today, defaults(), 8 * 60, 3);
      expect(slots.length).assertEqual(3);
      expect(slots[0].medicineId).assertEqual(1);
      expect(slots[0].isFirst).assertTrue();
      expect(slots[1].medicineId).assertEqual(2);
      expect(slots[1].isFirst).assertTrue();
      expect(slots[2].medicineId).assertEqual(1);
      expect(slots[2].isFirst).assertFalse();
    });
    it('first_pending_before_due_is_kept', 0, () => {
      expect(decideFirstReminderAction({
        firstReminded: false,
        reminderId: 11,
        dueAt: 5000,
        systemValid: true,
        systemDueAt: 5000,
        now: 4999,
        legacyDuePassed: false,
        planFirst: true
      })).assertEqual(FirstReminderAction.KEEP);
    });
    it('first_agent_triggered_while_valid_retires_without_republish', 0, () => {
      expect(decideFirstReminderAction({
        firstReminded: false,
        reminderId: 11,
        dueAt: 5000,
        systemValid: true,
        systemDueAt: 5000,
        now: 5000,
        legacyDuePassed: false,
        planFirst: true
      })).assertEqual(FirstReminderAction.DELIVERED);
    });
    it('first_missing_after_due_was_dismissed_and_is_not_resent', 0, () => {
      expect(decideFirstReminderAction({
        firstReminded: false,
        reminderId: 11,
        dueAt: 5000,
        systemValid: false,
        systemDueAt: 0,
        now: 6000,
        legacyDuePassed: true,
        planFirst: true
      })).assertEqual(FirstReminderAction.DELIVERED);
    });
    it('first_missing_before_due_is_scheduled_again', 0, () => {
      expect(decideFirstReminderAction({
        firstReminded: false,
        reminderId: 11,
        dueAt: 5000,
        systemValid: false,
        systemDueAt: 0,
        now: 4999,
        legacyDuePassed: false,
        planFirst: true
      })).assertEqual(FirstReminderAction.SCHEDULE);
    });
    it('first_not_yet_scheduled_in_window_is_scheduled', 0, () => {
      expect(decideFirstReminderAction({
        firstReminded: false,
        reminderId: 0,
        dueAt: 0,
        systemValid: false,
        systemDueAt: 0,
        now: 5000,
        legacyDuePassed: true,
        planFirst: true
      })).assertEqual(FirstReminderAction.SCHEDULE);
    });
    it('first_already_reminded_only_cleans_tracked_reminder', 0, () => {
      expect(decideFirstReminderAction({
        firstReminded: true,
        reminderId: 11,
        dueAt: 5000,
        systemValid: true,
        systemDueAt: 5000,
        now: 6000,
        legacyDuePassed: true,
        planFirst: false
      })).assertEqual(FirstReminderAction.CLEAR);
      expect(decideFirstReminderAction({
        firstReminded: true,
        reminderId: 0,
        dueAt: 0,
        systemValid: false,
        systemDueAt: 0,
        now: 6000,
        legacyDuePassed: true,
        planFirst: false
      })).assertEqual(FirstReminderAction.NONE);
    });
    it('legacy_first_uses_system_target_or_old_deadline', 0, () => {
      expect(decideFirstReminderAction({
        firstReminded: false,
        reminderId: 11,
        dueAt: 0,
        systemValid: true,
        systemDueAt: 5000,
        now: 6000,
        legacyDuePassed: false,
        planFirst: true
      })).assertEqual(FirstReminderAction.DELIVERED);
      expect(decideFirstReminderAction({
        firstReminded: false,
        reminderId: 11,
        dueAt: 0,
        systemValid: true,
        systemDueAt: 5000,
        now: 4999,
        legacyDuePassed: false,
        planFirst: true
      })).assertEqual(FirstReminderAction.KEEP);
      expect(decideFirstReminderAction({
        firstReminded: false,
        reminderId: 11,
        dueAt: 0,
        systemValid: false,
        systemDueAt: 0,
        now: 6000,
        legacyDuePassed: true,
        planFirst: true
      })).assertEqual(FirstReminderAction.DELIVERED);
    });
    it('normalize_settings_clamps_bounds', 0, () => {
      const low = normalizeReminderSettings(0, -1, 99);
      expect(low.advanceDays).assertEqual(1);
      expect(low.hour).assertEqual(0);
      expect(low.minute).assertEqual(59);
      const high = normalizeReminderSettings(31, 24, -5);
      expect(high.advanceDays).assertEqual(30);
      expect(high.hour).assertEqual(23);
      expect(high.minute).assertEqual(0);
      const fallback = normalizeReminderSettings(Number.NaN, Number.NaN, Number.NaN);
      expect(fallback.advanceDays).assertEqual(7);
      expect(fallback.hour).assertEqual(9);
      expect(fallback.minute).assertEqual(0);
    });
  });
}
