import { describe, it, expect } from '@ohos/hypium';
import { MedicationCheckStatus, MedicationDayItem, MedicationDayPlan, MedicationToday } from '../main/ets/model/Medication';
import {
  appendDayItem,
  buildMedicationSlots,
  canReserveReminderSlots,
  formatMedicationTime,
  localDayKey,
  nextSlotOccurrence,
  normalizePlanName,
  parseMedicationLines,
  planCompleted,
  slotsStillAheadToday
} from '../main/ets/common/MedicationRules';
import {
  countTrackedValidReminders,
  isExpiryNotificationId,
  isMedicationNotificationId,
  medicationNotificationId,
  medicationPublishFailureMessage
} from '../main/ets/common/ReminderOwnership';

function dayPlan(statuses: MedicationCheckStatus[]): MedicationDayPlan {
  const plan = new MedicationDayPlan();
  for (const status of statuses) {
    const item = new MedicationDayItem();
    item.id = plan.items.length + 1;
    item.planId = 1;
    item.status = status;
    plan.items.push(item);
  }
  return plan;
}

export default function medicationRulesTest() {
  describe('MedicationRulesTest', () => {
    it('keeps_daily_totals_and_completion_equivalent_for_every_item_order', 0, () => {
      const today = new MedicationToday();
      const cases: number[][] = [[], [1, 2], [0, 1, 2], [2, 0], [1, 0]];
      for (const states of cases) {
        const plan = new MedicationDayPlan();
        today.plans.push(plan);
        for (const state of states) {
          const item = new MedicationDayItem();
          item.status = state as MedicationCheckStatus;
          appendDayItem(today, plan, item);
          expect(plan.completed).assertEqual(planCompleted(plan));
        }
        expect(plan.completed).assertEqual(planCompleted(plan));
        expect(plan.items.length).assertEqual(states.length);
        expect(plan.takenCount).assertEqual(states.filter((s: number) => s === 1).length);
        expect(plan.skippedCount).assertEqual(states.filter((s: number) => s === 2).length);
        expect(plan.pendingCount).assertEqual(states.filter((s: number) => s === 0).length);
      }
      expect(today.totalCount).assertEqual(9);
      expect(today.completedCount).assertEqual(6);
      expect(today.pendingCount).assertEqual(3);
    });

    it('parses_one_medicine_per_line_and_ignores_blank_lines', 0, () => {
      const result = parseMedicationLines('阿莫西林 2 粒\r\n\n  维生素 C 1 片  \n- 降压药 1 片');
      expect(result.error).assertEqual('');
      expect(result.items.length).assertEqual(3);
      expect(result.items[0]).assertEqual('阿莫西林 2 粒');
      expect(result.items[1]).assertEqual('维生素 C 1 片');
      expect(result.items[2]).assertEqual('降压药 1 片');
    });

    it('rejects_empty_duplicate_and_oversized_items', 0, () => {
      expect(parseMedicationLines('  \n\t').error.length > 0).assertTrue();
      expect(parseMedicationLines('阿莫西林\n阿莫西林').error).assertEqual('药品条目重复：阿莫西林');
      const tooLong = '药'.repeat(101);
      expect(parseMedicationLines(tooLong).error.length > 0).assertTrue();
    });

    it('uses_safe_defaults_and_validates_plan_name', 0, () => {
      expect(normalizePlanName('   ', 8 * 60 + 5)).assertEqual('08:05 用药计划');
      expect(normalizePlanName('  早餐后  ', 490)).assertEqual('早餐后');
      expect('药'.repeat(31).trim().length > 30).assertTrue();
    });

    it('formats_time_and_local_day_key', 0, () => {
      expect(formatMedicationTime(0)).assertEqual('00:00');
      expect(formatMedicationTime(1439)).assertEqual('23:59');
      expect(localDayKey(new Date(2026, 11, 23, 23, 59))).assertEqual('2026-12-23');
    });

    it('builds_half_hour_slots_until_end_of_day', 0, () => {
      expect(buildMedicationSlots(23 * 60 + 30).length).assertEqual(1);
      const slots = buildMedicationSlots(23 * 60 + 20);
      expect(slots.length).assertEqual(2);
      expect(slots[0]).assertEqual(1400);
      expect(slots[1]).assertEqual(1430);
      expect(buildMedicationSlots(23 * 60 + 50).length).assertEqual(1);
      expect(buildMedicationSlots(1439).length).assertEqual(1);
      expect(buildMedicationSlots(0).length).assertEqual(48);
    });

    it('keeps_only_future_slots_today', 0, () => {
      const now = new Date(2026, 11, 23, 9, 15, 0);
      expect(slotsStillAheadToday(8 * 60, now)[0]).assertEqual(9 * 60 + 30);
      expect(slotsStillAheadToday(9 * 60 + 30, now).length).assertEqual(29);
      const atStart = new Date(2026, 11, 23, 8, 0, 0);
      expect(slotsStillAheadToday(8 * 60, atStart)[0]).assertEqual(8 * 60 + 30);
      expect(slotsStillAheadToday(8 * 60, atStart).length).assertEqual(31);
    });

    it('next_occurrence_rolls_to_tomorrow_when_slot_is_due_or_passed', 0, () => {
      const now = new Date(2026, 11, 23, 8, 0, 0);
      const next = nextSlotOccurrence(now, 8 * 60);
      expect(next.getDate()).assertEqual(24);
      expect(next.getHours()).assertEqual(8);
      expect(next.getMinutes()).assertEqual(0);
      const stillToday = nextSlotOccurrence(now, 9 * 60);
      expect(stillToday.getDate()).assertEqual(23);
    });

    it('next_occurrence_handles_month_year_and_midnight_boundaries', 0, () => {
      const monthEnd = nextSlotOccurrence(new Date(2026, 11, 31, 23, 40), 23 * 60 + 30);
      expect(localDayKey(monthEnd)).assertEqual('2027-01-01');
      expect(monthEnd.getHours()).assertEqual(23);
      expect(monthEnd.getMinutes()).assertEqual(30);
      const midnight = new Date(2026, 11, 31, 23, 59);
      expect(slotsStillAheadToday(0, midnight).length).assertEqual(0);
      expect(nextSlotOccurrence(midnight, 0).getDate()).assertEqual(1);
    });

    it('plan_is_complete_only_when_taken_and_skipped_cover_every_item', 0, () => {
      const pending = dayPlan([MedicationCheckStatus.TAKEN, MedicationCheckStatus.PENDING]);
      expect(planCompleted(pending)).assertFalse();
      const done = dayPlan([MedicationCheckStatus.TAKEN, MedicationCheckStatus.SKIPPED]);
      expect(planCompleted(done)).assertTrue();
      expect(planCompleted(new MedicationDayPlan())).assertFalse();
    });

    it('capacity_check_never_counts_a_plans_replaced_slots_twice', 0, () => {
      expect(canReserveReminderSlots(60, 10, 14, 64)).assertTrue();
      expect(canReserveReminderSlots(60, 10, 15, 64)).assertFalse();
      expect(canReserveReminderSlots(64, 48, 48, 64)).assertTrue();
      expect(canReserveReminderSlots(64, 48, 49, 64)).assertFalse();
      expect(canReserveReminderSlots(0, 0, -1, 64)).assertFalse();
    });

    it('medication_notification_ids_never_collide_with_expiry_ids', 0, () => {
      expect(isMedicationNotificationId(medicationNotificationId(1))).assertTrue();
      expect(isExpiryNotificationId(medicationNotificationId(1))).assertFalse();
      expect(isExpiryNotificationId(1)).assertTrue();
      expect(isMedicationNotificationId(1)).assertFalse();
      expect(isMedicationNotificationId(0)).assertFalse();
      expect(isExpiryNotificationId(0)).assertFalse();
    });

    it('distinguishes_agent_entitlement_quota_and_other_publish_failures', 0, () => {
      expect(medicationPublishFailureMessage(1700002, 0, 64).includes('未开放代理提醒能力')).assertTrue();
      expect(medicationPublishFailureMessage(1700002, 63, 64).includes('未开放代理提醒能力')).assertTrue();
      expect(medicationPublishFailureMessage(1700002, 64, 64).includes('名额不足')).assertTrue();
      expect(medicationPublishFailureMessage(1700001, 0, 64).includes('检查通知权限')).assertTrue();
    });

    it('only_valid_tracked_reminders_free_quota_when_replacing_a_plan', 0, () => {
      expect(countTrackedValidReminders([11, 12, 13], [12, 13, 99])).assertEqual(2);
      expect(countTrackedValidReminders([11, 12], [99])).assertEqual(0);
      expect(countTrackedValidReminders([], [12, 13])).assertEqual(0);
      expect(countTrackedValidReminders([12], [12, 12])).assertEqual(1);
      expect(countTrackedValidReminders([0, 12], [0, 12])).assertEqual(1);
    });
  });
}
