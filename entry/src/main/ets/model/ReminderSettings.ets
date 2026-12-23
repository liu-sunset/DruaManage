export const MIN_ADVANCE_DAYS = 1;
export const MAX_ADVANCE_DAYS = 30;
export const DEFAULT_ADVANCE_DAYS = 7;
export const DEFAULT_REMINDER_HOUR = 9;
export const DEFAULT_REMINDER_MINUTE = 0;

export class ReminderSettings {
  advanceDays: number = DEFAULT_ADVANCE_DAYS;
  hour: number = DEFAULT_REMINDER_HOUR;
  minute: number = DEFAULT_REMINDER_MINUTE;

  constructor(advanceDays: number = DEFAULT_ADVANCE_DAYS, hour: number = DEFAULT_REMINDER_HOUR,
    minute: number = DEFAULT_REMINDER_MINUTE) {
    this.advanceDays = advanceDays;
    this.hour = hour;
    this.minute = minute;
  }
}

function clampInt(value: number, min: number, max: number, fallback: number): number {
  if (!Number.isFinite(value)) {
    return fallback;
  }
  const intValue = Math.trunc(value);
  if (intValue < min) {
    return min;
  }
  if (intValue > max) {
    return max;
  }
  return intValue;
}

export function normalizeReminderSettings(advanceDays: number, hour: number, minute: number): ReminderSettings {
  return new ReminderSettings(
    clampInt(advanceDays, MIN_ADVANCE_DAYS, MAX_ADVANCE_DAYS, DEFAULT_ADVANCE_DAYS),
    clampInt(hour, 0, 23, DEFAULT_REMINDER_HOUR),
    clampInt(minute, 0, 59, DEFAULT_REMINDER_MINUTE)
  );
}
