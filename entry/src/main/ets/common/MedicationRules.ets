import { MedicationCheckStatus, MedicationDayItem, MedicationDayPlan, MedicationToday } from '../model/Medication';

export const MAX_PLAN_NAME_LENGTH: number = 30;
export const MAX_MEDICATION_ITEM_LENGTH: number = 100;
export const MAX_MEDICATION_ITEMS: number = 30;
export const MINUTES_PER_DAY: number = 24 * 60;
export const MEDICATION_INTERVAL_MINUTES: number = 30;

export class MedicationParseResult {
  items: string[] = [];
  error: string = '';
}

function pad2(value: number): string {
  return value < 10 ? '0' + value.toString() : value.toString();
}

export function formatMedicationTime(minutes: number): string {
  const safe = Math.max(0, Math.min(MINUTES_PER_DAY - 1, Math.floor(minutes)));
  return pad2(Math.floor(safe / 60)) + ':' + pad2(safe % 60);
}

export function localDayKey(date: Date): string {
  return date.getFullYear().toString() + '-' + pad2(date.getMonth() + 1) + '-' + pad2(date.getDate());
}

export function normalizePlanName(name: string, timeMinutes: number): string {
  const trimmed = name.trim();
  if (trimmed.length === 0) {
    return formatMedicationTime(timeMinutes) + ' 用药计划';
  }
  return trimmed;
}

export function parseMedicationLines(input: string): MedicationParseResult {
  const result = new MedicationParseResult();
  const lines = input.replace(/\r\n/g, '\n').replace(/\r/g, '\n').split('\n');
  const seen: string[] = [];
  for (const raw of lines) {
    const trimmed = raw.trim();
    if (trimmed.length === 0) {
      continue;
    }
    // Accept pasted TODO-style bullets or numbered lines, but keep the medicine text itself unchanged.
    const item = trimmed.replace(/^(?:[-*•·]\s+|\d{1,2}[.、)]\s+)/, '').trim();
    if (item.length === 0) {
      continue;
    }
    if (item.length > MAX_MEDICATION_ITEM_LENGTH) {
      result.error = `每种药最多 ${MAX_MEDICATION_ITEM_LENGTH} 个字符`;
      return result;
    }
    if (seen.includes(item)) {
      result.error = `药品条目重复：${item}`;
      return result;
    }
    seen.push(item);
    result.items.push(item);
    if (result.items.length > MAX_MEDICATION_ITEMS) {
      result.error = `一个计划最多 ${MAX_MEDICATION_ITEMS} 项`;
      return result;
    }
  }
  if (result.items.length === 0) {
    result.error = '请至少输入一种药，每行一种';
  }
  return result;
}

export function validatePlanName(name: string): string {
  if (name.trim().length > MAX_PLAN_NAME_LENGTH) {
    return `计划名称最多 ${MAX_PLAN_NAME_LENGTH} 个字符`;
  }
  return '';
}

export function buildMedicationSlots(timeMinutes: number): number[] {
  const start = Math.max(0, Math.min(MINUTES_PER_DAY - 1, Math.floor(timeMinutes)));
  const slots: number[] = [];
  for (let at = start; at < MINUTES_PER_DAY; at += MEDICATION_INTERVAL_MINUTES) {
    slots.push(at);
  }
  return slots;
}

export function dateAtLocalMinutes(day: Date, slotMinutes: number): Date {
  return new Date(day.getFullYear(), day.getMonth(), day.getDate(), Math.floor(slotMinutes / 60), slotMinutes % 60, 0, 0);
}

export function nextSlotOccurrence(now: Date, slotMinutes: number): Date {
  const candidate = dateAtLocalMinutes(now, slotMinutes);
  if (candidate.getTime() > now.getTime()) {
    return candidate;
  }
  return new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1,
    Math.floor(slotMinutes / 60), slotMinutes % 60, 0, 0);
}

export function slotsStillAheadToday(timeMinutes: number, now: Date): number[] {
  const result: number[] = [];
  for (const slot of buildMedicationSlots(timeMinutes)) {
    if (dateAtLocalMinutes(now, slot).getTime() > now.getTime()) {
      result.push(slot);
    }
  }
  return result;
}

export function appendDayItem(today: MedicationToday, plan: MedicationDayPlan, item: MedicationDayItem): void {
  plan.items.push(item);
  today.totalCount++;
  if (item.status === MedicationCheckStatus.TAKEN) {
    plan.takenCount++;
    today.completedCount++;
  } else if (item.status === MedicationCheckStatus.SKIPPED) {
    plan.skippedCount++;
    today.completedCount++;
  } else {
    plan.pendingCount++;
    today.pendingCount++;
  }
  // Match planCompleted even for legacy status values: only PENDING blocks completion.
  plan.completed = (plan.items.length === 1 || plan.completed) && item.status !== MedicationCheckStatus.PENDING;
}

export function planCompleted(plan: MedicationDayPlan): boolean {
  if (plan.items.length === 0) {
    return false;
  }
  for (const item of plan.items) {
    if (item.status === MedicationCheckStatus.PENDING) {
      return false;
    }
  }
  return true;
}

export function canReserveReminderSlots(currentValid: number, replacing: number,
  needed: number, maxReminders: number): boolean {
  if (needed < 0 || replacing < 0 || currentValid < 0) {
    return false;
  }
  return currentValid - Math.min(currentValid, replacing) + needed <= maxReminders;
}
