const MS_PER_DAY = 24 * 60 * 60 * 1000;

export function epochDayFromYmd(year: number, month: number, day: number): number {
  return Math.floor(Date.UTC(year, month - 1, day) / MS_PER_DAY);
}

export function dateToEpochDay(date: Date): number {
  return Math.floor(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / MS_PER_DAY);
}

export function todayEpochDay(): number {
  return dateToEpochDay(new Date());
}

export function diffDays(expiryDay: number, today?: number): number {
  const base = today === undefined ? todayEpochDay() : today;
  return expiryDay - base;
}

export function minutesOfDay(date?: Date): number {
  const d = date === undefined ? new Date() : date;
  return d.getHours() * 60 + d.getMinutes();
}

export function formatEpochDay(day: number): string {
  const d = new Date(day * MS_PER_DAY);
  const year = d.getUTCFullYear();
  const month = d.getUTCMonth() + 1;
  const date = d.getUTCDate();
  const pad = (n: number): string => n < 10 ? `0${n}` : `${n}`;
  return `${year}-${pad(month)}-${pad(date)}`;
}
