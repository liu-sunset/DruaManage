import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Medicine } from '../model/Medicine';
import { MedicineService } from './MedicineService';
import { buildReminderPlan } from '../common/ReminderPlan';
import { allocateReminderSlots, ReminderSlot } from '../common/ReminderAllocator';
import { todayEpochDay } from '../common/DateUtils';

const DOMAIN = 0x0000;
const TAG = 'ReminderService';
const BUNDLE_NAME = 'com.example.druamanage';
const ABILITY_NAME = 'EntryAbility';
const MAX_REMINDERS = 30;
const QUOTA_EXCEEDED = 1700002;
const MS_PER_DAY = 24 * 60 * 60 * 1000;

class PublishResult {
  reminderId: number = 0;
  errorCode: number = 0;

  constructor(reminderId: number, errorCode: number) {
    this.reminderId = reminderId;
    this.errorCode = errorCode;
  }
}

export class ReminderService {
  private static reconcilePromise: Promise<void> | null = null;
  private static reconcileQueued: boolean = false;

  private static notificationId(medicineId: number, isT7: boolean): number {
    return medicineId * 2 + (isT7 ? 0 : 1);
  }

  private static dateTimeFor(epochDay: number, hour: number): reminderAgentManager.LocalDateTime {
    const d = new Date(epochDay * MS_PER_DAY);
    return {
      year: d.getUTCFullYear(),
      month: d.getUTCMonth() + 1,
      day: d.getUTCDate(),
      hour: hour,
      minute: 0,
      second: 0
    };
  }

  private static buildCalendarRequest(m: Medicine, isT7: boolean): reminderAgentManager.ReminderRequestCalendar {
    const targetDay = isT7 ? m.expiryDay - 7 : m.expiryDay;
    const title = isT7 ? '药品即将过期' : '药品今天到期';
    const content = isT7 ? `${m.name} 将在 7 天后过期，请及时购买新药` : `${m.name} 今天到期，请检查是否已购新药`;
    return {
      reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
      dateTime: ReminderService.dateTimeFor(targetDay, 9),
      title: title,
      content: content,
      expiredContent: title,
      wantAgent: {
        pkgName: BUNDLE_NAME,
        abilityName: ABILITY_NAME,
        parameters: { 'medicineId': `${m.id}` }
      },
      notificationId: ReminderService.notificationId(m.id, isT7),
      slotType: notificationManager.SlotType.SOCIAL_COMMUNICATION
    };
  }

  private static async tryPublish(req: reminderAgentManager.ReminderRequestCalendar): Promise<PublishResult> {
    try {
      const reminderId = await reminderAgentManager.publishReminder(req);
      return new PublishResult(reminderId, 0);
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'publishReminder failed, code=%{public}d message=%{public}s', e.code, e.message);
      return new PublishResult(0, e.code);
    }
  }

  private static async tryCancel(id: number): Promise<void> {
    if (id <= 0) {
      return;
    }
    try {
      await reminderAgentManager.cancelReminder(id);
    } catch (err) {
      const e = err as BusinessError;
      if (e.code !== 1700003 && e.code !== 1700004) {
        hilog.warn(DOMAIN, TAG, 'cancelReminder failed, code=%{public}d message=%{public}s', e.code, e.message);
      }
    }
  }

  private static markDirty(id: number, dirtyIds: number[]): void {
    if (!dirtyIds.includes(id)) {
      dirtyIds.push(id);
    }
  }

  private static findMedicine(list: Medicine[], id: number): Medicine | null {
    for (const m of list) {
      if (m.id === id) {
        return m;
      }
    }
    return null;
  }

  private static isTracked(list: Medicine[], reminderId: number): boolean {
    for (const m of list) {
      if (m.reminderT7 === reminderId || m.reminderT0 === reminderId) {
        return true;
      }
    }
    return false;
  }

  private static hasSlot(slots: ReminderSlot[], medicineId: number, isT7: boolean): boolean {
    for (const slot of slots) {
      if (slot.medicineId === medicineId && slot.isT7 === isT7) {
        return true;
      }
    }
    return false;
  }

  static async applyFor(m: Medicine): Promise<Medicine> {
    await ReminderService.tryCancel(m.reminderT7);
    await ReminderService.tryCancel(m.reminderT0);
    m.reminderT7 = 0;
    m.reminderT0 = 0;
    const plan = buildReminderPlan(m.expiryDay);
    let quotaExceeded = false;
    if (plan.t7) {
      const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, true));
      m.reminderT7 = result.reminderId;
      quotaExceeded = result.errorCode === QUOTA_EXCEEDED;
    }
    if (plan.t0 && !quotaExceeded) {
      const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, false));
      m.reminderT0 = result.reminderId;
    }
    return m;
  }

  static async cancelFor(m: Medicine): Promise<void> {
    await ReminderService.tryCancel(m.reminderT7);
    await ReminderService.tryCancel(m.reminderT0);
    m.reminderT7 = 0;
    m.reminderT0 = 0;
  }

  static reconcile(): Promise<void> {
    if (ReminderService.reconcilePromise !== null) {
      ReminderService.reconcileQueued = true;
      return ReminderService.reconcilePromise;
    }
    ReminderService.reconcilePromise = ReminderService.runReconcile();
    return ReminderService.reconcilePromise;
  }

  private static async runReconcile(): Promise<void> {
    try {
      do {
        ReminderService.reconcileQueued = false;
        await ReminderService.reconcileOnce();
      } while (ReminderService.reconcileQueued);
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, TAG, 'reconcile failed, code=%{public}d message=%{public}s', e.code, e.message);
    } finally {
      ReminderService.reconcilePromise = null;
    }
  }

  private static async reconcileOnce(): Promise<void> {
    const today = todayEpochDay();
    const medicines = await MedicineService.list(false);
    const dirtyIds: number[] = [];

    for (const m of medicines) {
      const plan = buildReminderPlan(m.expiryDay, today);
      if (m.reminderT7 > 0 && !plan.t7) {
        await ReminderService.tryCancel(m.reminderT7);
        m.reminderT7 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
      if (m.reminderT0 > 0 && !plan.t0) {
        await ReminderService.tryCancel(m.reminderT0);
        m.reminderT0 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
    }

    const allowed = allocateReminderSlots(medicines, today, MAX_REMINDERS);
    for (const m of medicines) {
      if (m.reminderT7 > 0 && !ReminderService.hasSlot(allowed, m.id, true)) {
        await ReminderService.tryCancel(m.reminderT7);
        m.reminderT7 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
      if (m.reminderT0 > 0 && !ReminderService.hasSlot(allowed, m.id, false)) {
        await ReminderService.tryCancel(m.reminderT0);
        m.reminderT0 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
    }

    const valid = await reminderAgentManager.getAllValidReminders();
    const validIds: number[] = [];
    for (const info of valid) {
      validIds.push(info.reminderId);
    }

    for (const m of medicines) {
      if (m.reminderT7 > 0 && !validIds.includes(m.reminderT7)) {
        await ReminderService.tryCancel(m.reminderT7);
        m.reminderT7 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
      if (m.reminderT0 > 0 && !validIds.includes(m.reminderT0)) {
        await ReminderService.tryCancel(m.reminderT0);
        m.reminderT0 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
    }

    for (const info of valid) {
      if (!ReminderService.isTracked(medicines, info.reminderId)) {
        await ReminderService.tryCancel(info.reminderId);
      }
    }

    let quotaExceeded = false;
    for (const slot of allowed) {
      const m = ReminderService.findMedicine(medicines, slot.medicineId);
      if (m === null) {
        continue;
      }
      if (slot.isT7 && m.reminderT7 === 0) {
        const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, true));
        if (result.reminderId > 0) {
          m.reminderT7 = result.reminderId;
          ReminderService.markDirty(m.id, dirtyIds);
        } else if (result.errorCode === QUOTA_EXCEEDED) {
          quotaExceeded = true;
          break;
        }
      } else if (!slot.isT7 && m.reminderT0 === 0) {
        const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, false));
        if (result.reminderId > 0) {
          m.reminderT0 = result.reminderId;
          ReminderService.markDirty(m.id, dirtyIds);
        } else if (result.errorCode === QUOTA_EXCEEDED) {
          quotaExceeded = true;
          break;
        }
      }
    }

    if (quotaExceeded) {
      const rebuilt = await ReminderService.rebuildAll(medicines, today);
      if (rebuilt) {
        return;
      }
    }

    for (const id of dirtyIds) {
      const m = ReminderService.findMedicine(medicines, id);
      if (m !== null) {
        await MedicineService.save(m);
      }
    }
  }

  private static async rebuildAll(medicines: Medicine[], today: number): Promise<boolean> {
    try {
      await reminderAgentManager.cancelAllReminders();
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'cancelAllReminders failed, code=%{public}d message=%{public}s', e.code, e.message);
      return false;
    }

    for (const m of medicines) {
      m.reminderT7 = 0;
      m.reminderT0 = 0;
    }
    for (const m of medicines) {
      await MedicineService.save(m);
    }

    const allowed = allocateReminderSlots(medicines, today, MAX_REMINDERS);
    let stopPublishing = false;
    for (const slot of allowed) {
      if (stopPublishing) {
        break;
      }
      const m = ReminderService.findMedicine(medicines, slot.medicineId);
      if (m === null) {
        continue;
      }
      const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, slot.isT7));
      if (result.reminderId > 0) {
        if (slot.isT7) {
          m.reminderT7 = result.reminderId;
        } else {
          m.reminderT0 = result.reminderId;
        }
      } else if (result.errorCode === QUOTA_EXCEEDED) {
        stopPublishing = true;
      }
    }

    for (const m of medicines) {
      await MedicineService.save(m);
    }
    return true;
  }
}

