import { MedicineStatus } from '../model/Medicine';
import { diffDays } from './DateUtils';

export function statusOf(expiryDay: number, today?: number): MedicineStatus {
  const diff = diffDays(expiryDay, today);
  if (diff < 0) {
    return MedicineStatus.EXPIRED;
  }
  if (diff <= 7) {
    return MedicineStatus.EXPIRING;
  }
  return MedicineStatus.NORMAL;
}

export function statusText(status: MedicineStatus): string {
  if (status === MedicineStatus.EXPIRED) {
    return '已过期';
  }
  if (status === MedicineStatus.EXPIRING) {
    return '即将过期';
  }
  return '正常';
}

export function countdownText(daysLeft: number): string {
  if (daysLeft < 0) {
    return `已过期${-daysLeft}天`;
  }
  if (daysLeft === 0) {
    return '今天到期';
  }
  return `剩余${daysLeft}天`;
}

/** Spaced display copy for the Morning Mist Notes interface. */
export function countdownDisplay(daysLeft: number): string {
  if (daysLeft < 0) {
    return `已过期 ${-daysLeft} 天`;
  }
  if (daysLeft === 0) {
    return '今天到期';
  }
  return `剩余 ${daysLeft} 天`;
}
