import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Medicine } from '../model/Medicine';
import { ReminderSettings } from '../model/ReminderSettings';
import { MedicineService } from './MedicineService';
import { ReminderSettingsService } from './ReminderSettingsService';
import {
  buildReminderPlan,
  decideFirstReminderAction,
  FirstReminderAction,
  isFirstReminderDue
} from '../common/ReminderPlan';
import { allocateReminderSlots, ReminderSlot } from '../common/ReminderAllocator';
import { diffDays, minutesOfDay, todayEpochDay } from '../common/DateUtils';
import { isExpiryNotificationId } from '../common/ReminderOwnership';
import { ReminderMutationLock } from '../common/ReminderMutationLock';

const DOMAIN = 0x0000;
const TAG = 'ReminderService';
const BUNDLE_NAME = 'com.example.druamanage';
const ABILITY_NAME = 'EntryAbility';
const MAX_REMINDERS = 30;
const QUOTA_EXCEEDED = 1700002;
const MS_PER_DAY = 24 * 60 * 60 * 1000;
const IMMEDIATE_DELAY_MS = 5000;

class PublishResult {
  reminderId: number = 0;
  errorCode: number = 0;

  constructor(reminderId: number, errorCode: number) {
    this.reminderId = reminderId;
    this.errorCode = errorCode;
  }
}

class ValidReminderItem {
  reminderId: number = 0;
  dueAt: number = 0;
  expiryOwned: boolean = false;

  constructor(reminderId: number, dueAt: number, expiryOwned: boolean) {
    this.reminderId = reminderId;
    this.dueAt = dueAt;
    this.expiryOwned = expiryOwned;
  }
}

export class ReminderService {
  private static reconcilePromise: Promise<void> | null = null;
  private static reconcileQueued: boolean = false;
  private static forceRebuild: boolean = false;

  private static notificationId(medicineId: number, isFirst: boolean): number {
    return medicineId * 2 + (isFirst ? 0 : 1);
  }

  private static targetAt(epochDay: number, hour: number, minute: number): number {
    const d = new Date(epochDay * MS_PER_DAY);
    return new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), hour, minute, 0, 0).getTime();
  }

  private static targetAtForFirst(m: Medicine, settings: ReminderSettings): number {
    return ReminderService.targetAt(m.expiryDay - settings.advanceDays, settings.hour, settings.minute);
  }

  private static targetAtForExpiry(m: Medicine, settings: ReminderSettings): number {
    return ReminderService.targetAt(m.expiryDay, settings.hour, settings.minute);
  }

  private static immediateTargetAt(now: number): number {
    const target = new Date(now + IMMEDIATE_DELAY_MS);
    target.setMilliseconds(0);
    return target.getTime();
  }

  private static dateTimeFor(targetAt: number): reminderAgentManager.LocalDateTime {
    const d = new Date(targetAt);
    return {
      year: d.getFullYear(),
      month: d.getMonth() + 1,
      day: d.getDate(),
      hour: d.getHours(),
      minute: d.getMinutes(),
      second: d.getSeconds()
    };
  }

  private static buildRequest(m: Medicine, isFirst: boolean, targetAt: number, title: string,
    content: string): reminderAgentManager.ReminderRequestCalendar {
    return {
      reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
      dateTime: ReminderService.dateTimeFor(targetAt),
      title: title,
      content: content,
      expiredContent: title,
      wantAgent: {
        pkgName: BUNDLE_NAME,
        abilityName: ABILITY_NAME,
        parameters: { 'medicineId': `${m.id}` }
      },
      notificationId: ReminderService.notificationId(m.id, isFirst),
      slotType: notificationManager.SlotType.SOCIAL_COMMUNICATION
    };
  }

  private static buildCalendarRequest(m: Medicine, isFirst: boolean,
    settings: ReminderSettings): reminderAgentManager.ReminderRequestCalendar {
    const targetAt = isFirst ? ReminderService.targetAtForFirst(m, settings) :
      ReminderService.targetAtForExpiry(m, settings);
    const title = isFirst ? '药品即将过期' : '药品今天到期';
    const content = isFirst ?
      `${m.name} 还有 ${settings.advanceDays} 天到期，请及时购买新药` :
      `${m.name} 今天到期，请检查是否已购新药`;
    return ReminderService.buildRequest(m, isFirst, targetAt, title, content);
  }

  private static buildImmediateRequest(m: Medicine,
    settings: ReminderSettings, now: number): reminderAgentManager.ReminderRequestCalendar {
    const diff = diffDays(m.expiryDay);
    const title = diff <= 0 ? '药品今天到期' : '药品即将过期';
    const content = diff <= 0 ?
      `${m.name} 今天到期，请检查是否已购新药` :
      `${m.name} 还有 ${diff} 天到期，请及时购买新药`;
    return ReminderService.buildRequest(m, true, ReminderService.immediateTargetAt(now), title, content);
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

  private static hasSlot(slots: ReminderSlot[], medicineId: number, isFirst: boolean): boolean {
    for (const slot of slots) {
      if (slot.medicineId === medicineId && slot.isFirst === isFirst) {
        return true;
      }
    }
    return false;
  }

  private static collectValidReminders(valid: reminderAgentManager.ReminderInfo[]): ValidReminderItem[] {
    const items: ValidReminderItem[] = [];
    for (const info of valid) {
      const req = info.reminderReq;
      const notificationId = req.notificationId === undefined ? 0 : req.notificationId;
      let dueAt = 0;
      if (req.reminderType === reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR) {
        const calendar = req as reminderAgentManager.ReminderRequestCalendar;
        if (calendar.dateTime !== undefined) {
          const dt = calendar.dateTime;
          const second = dt.second === undefined ? 0 : dt.second;
          dueAt = new Date(dt.year, dt.month - 1, dt.day, dt.hour, dt.minute, second, 0).getTime();
        }
      }
      items.push(new ValidReminderItem(info.reminderId, dueAt, isExpiryNotificationId(notificationId)));
    }
    return items;
  }

  private static findValidReminder(valid: ValidReminderItem[], reminderId: number): ValidReminderItem | null {
    if (reminderId <= 0) {
      return null;
    }
    for (const item of valid) {
      if (item.reminderId === reminderId) {
        return item;
      }
    }
    return null;
  }

  private static async settleFirstStates(medicines: Medicine[], valid: ValidReminderItem[], now: number,
    today: number, settings: ReminderSettings, nowMinutes: number, dirtyIds: number[]): Promise<void> {
    for (const m of medicines) {
      const info = ReminderService.findValidReminder(valid, m.reminderT7);
      const trackedId = m.reminderT7;
      const action = decideFirstReminderAction({
        firstReminded: m.firstReminded,
        reminderId: m.reminderT7,
        dueAt: m.firstDueAt,
        systemValid: info !== null,
        systemDueAt: info === null ? 0 : info.dueAt,
        now: now,
        legacyDuePassed: isFirstReminderDue(m.expiryDay, today, settings, nowMinutes),
        planFirst: buildReminderPlan(m.expiryDay, today, settings, nowMinutes, m.firstReminded).first
      });
      if (action === FirstReminderAction.KEEP) {
        if (info !== null && info.dueAt > 0 && m.firstDueAt !== info.dueAt) {
          m.firstDueAt = info.dueAt;
          ReminderService.markDirty(m.id, dirtyIds);
        }
      } else if (action === FirstReminderAction.SCHEDULE) {
        if (trackedId > 0) {
          await ReminderService.tryCancel(trackedId);
        }
        m.reminderT7 = 0;
        m.firstDueAt = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      } else if (action === FirstReminderAction.DELIVERED) {
        m.firstReminded = true;
        m.reminderT7 = 0;
        m.firstDueAt = 0;
        if (trackedId > 0) {
          await ReminderService.tryCancel(trackedId);
        }
        ReminderService.markDirty(m.id, dirtyIds);
      } else if (action === FirstReminderAction.CLEAR) {
        if (trackedId > 0) {
          await ReminderService.tryCancel(trackedId);
        }
        m.reminderT7 = 0;
        m.firstDueAt = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
    }
  }

  static async applyFor(m: Medicine): Promise<Medicine> {
    await ReminderService.tryCancel(m.reminderT7);
    await ReminderService.tryCancel(m.reminderT0);
    m.reminderT7 = 0;
    m.reminderT0 = 0;
    m.firstDueAt = 0;
    const today = todayEpochDay();
    const nowMinutes = minutesOfDay();
    const settings = ReminderSettingsService.get();
    const now = Date.now();
    const plan = buildReminderPlan(m.expiryDay, today, settings, nowMinutes, m.firstReminded);
    let quotaExceeded = false;
    if (plan.first) {
      if (plan.firstImmediate) {
        const result = await ReminderService.tryPublish(
          ReminderService.buildImmediateRequest(m, settings, now));
        m.reminderT7 = result.reminderId;
        m.firstDueAt = result.reminderId > 0 ? ReminderService.immediateTargetAt(now) : 0;
        quotaExceeded = result.errorCode === QUOTA_EXCEEDED;
      } else {
        const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, true, settings));
        m.reminderT7 = result.reminderId;
        m.firstDueAt = result.reminderId > 0 ? ReminderService.targetAtForFirst(m, settings) : 0;
        quotaExceeded = result.errorCode === QUOTA_EXCEEDED;
      }
    }
    if (plan.expiry && !quotaExceeded) {
      const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, false, settings));
      m.reminderT0 = result.reminderId;
    }
    return m;
  }

  static async cancelFor(m: Medicine): Promise<void> {
    await ReminderService.tryCancel(m.reminderT7);
    await ReminderService.tryCancel(m.reminderT0);
    m.reminderT7 = 0;
    m.reminderT0 = 0;
    m.firstDueAt = 0;
  }

  static reconcile(forceRebuild: boolean = false): Promise<void> {
    if (forceRebuild) {
      ReminderService.forceRebuild = true;
    }
    if (ReminderService.reconcilePromise !== null) {
      ReminderService.reconcileQueued = true;
      return ReminderService.reconcilePromise;
    }
    ReminderService.reconcilePromise = ReminderService.runReconcile();
    return ReminderService.reconcilePromise;
  }

  private static async runReconcile(): Promise<void> {
    try {
      await ReminderMutationLock.run(async (): Promise<void> => {
        do {
          ReminderService.reconcileQueued = false;
          const force = ReminderService.forceRebuild;
          ReminderService.forceRebuild = false;
          if (force) {
            await ReminderService.rebuildForCurrentSettings();
          } else {
            await ReminderService.reconcileOnce();
          }
        } while (ReminderService.reconcileQueued || ReminderService.forceRebuild);
      });
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, TAG, 'reconcile failed, code=%{public}d message=%{public}s', e.code, e.message);
    } finally {
      ReminderService.reconcilePromise = null;
    }
  }

  private static async rebuildForCurrentSettings(): Promise<void> {
    const today = todayEpochDay();
    const now = new Date();
    const settings = ReminderSettingsService.get();
    const medicines = await MedicineService.list(false);
    const rebuilt = await ReminderService.rebuildAll(medicines, today, settings, now);
    if (!rebuilt) {
      await ReminderService.reconcileOnce();
    }
  }

  private static async reconcileOnce(): Promise<void> {
    const today = todayEpochDay();
    const now = new Date();
    const nowMs = now.getTime();
    const nowMinutes = minutesOfDay(now);
    const settings = ReminderSettingsService.get();
    const medicines = await MedicineService.list(false);
    const dirtyIds: number[] = [];

    const valid = await reminderAgentManager.getAllValidReminders();
    const validItems = ReminderService.collectValidReminders(valid);

    await ReminderService.settleFirstStates(medicines, validItems, nowMs, today, settings, nowMinutes, dirtyIds);

    for (const m of medicines) {
      if (m.reminderT0 > 0 && ReminderService.findValidReminder(validItems, m.reminderT0) === null) {
        await ReminderService.tryCancel(m.reminderT0);
        m.reminderT0 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
    }

    const allowed = allocateReminderSlots(medicines, today, settings, nowMinutes, MAX_REMINDERS);
    for (const m of medicines) {
      if (m.reminderT7 > 0 && !ReminderService.hasSlot(allowed, m.id, true)) {
        await ReminderService.tryCancel(m.reminderT7);
        m.reminderT7 = 0;
        m.firstDueAt = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
      if (m.reminderT0 > 0 && !ReminderService.hasSlot(allowed, m.id, false)) {
        await ReminderService.tryCancel(m.reminderT0);
        m.reminderT0 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
    }

    for (const info of validItems) {
      // Only expiry reminders belong to this reconciler. Medication reminders use a disjoint ID range.
      if (info.expiryOwned &&
        !ReminderService.isTracked(medicines, info.reminderId)) {
        await ReminderService.tryCancel(info.reminderId);
      }
    }

    let quotaExceeded = false;
    for (const slot of allowed) {
      const m = ReminderService.findMedicine(medicines, slot.medicineId);
      if (m === null) {
        continue;
      }
      if (slot.isFirst && m.reminderT7 === 0) {
        const plan = buildReminderPlan(m.expiryDay, today, settings, nowMinutes, m.firstReminded);
        const request = plan.firstImmediate ?
          ReminderService.buildImmediateRequest(m, settings, nowMs) :
          ReminderService.buildCalendarRequest(m, true, settings);
        const targetAt = plan.firstImmediate ? ReminderService.immediateTargetAt(nowMs) :
          ReminderService.targetAtForFirst(m, settings);
        const result = await ReminderService.tryPublish(request);
        if (result.reminderId > 0) {
          m.reminderT7 = result.reminderId;
          m.firstDueAt = targetAt;
          ReminderService.markDirty(m.id, dirtyIds);
        } else if (result.errorCode === QUOTA_EXCEEDED) {
          quotaExceeded = true;
          break;
        }
      } else if (!slot.isFirst && m.reminderT0 === 0) {
        const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, false, settings));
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
      const rebuilt = await ReminderService.rebuildAll(medicines, today, settings, now);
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

  private static async rebuildAll(medicines: Medicine[], today: number, settings: ReminderSettings,
    now: Date): Promise<boolean> {
    const nowMs = now.getTime();
    const nowMinutes = minutesOfDay(now);
    const dirtyIds: number[] = [];
    try {
      // Never cancelAllReminders: it would also wipe medication plans owned by another reconciler.
      const valid = await reminderAgentManager.getAllValidReminders();
      const validItems = ReminderService.collectValidReminders(valid);
      await ReminderService.settleFirstStates(medicines, validItems, nowMs, today, settings, nowMinutes, dirtyIds);
      for (const info of valid) {
        const notificationId = info.reminderReq.notificationId === undefined ? 0 : info.reminderReq.notificationId;
        if (isExpiryNotificationId(notificationId)) {
          await ReminderService.tryCancel(info.reminderId);
        }
      }
      for (const m of medicines) {
        if (m.reminderT7 > 0) {
          await ReminderService.tryCancel(m.reminderT7);
        }
        if (m.reminderT0 > 0) {
          await ReminderService.tryCancel(m.reminderT0);
        }
      }
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'cancelAllReminders failed, code=%{public}d message=%{public}s', e.code, e.message);
      return false;
    }

    for (const m of medicines) {
      m.reminderT7 = 0;
      m.reminderT0 = 0;
      m.firstDueAt = 0;
    }
    for (const m of medicines) {
      await MedicineService.save(m);
    }

    const allowed = allocateReminderSlots(medicines, today, settings, nowMinutes, MAX_REMINDERS);
    let stopPublishing = false;
    for (const slot of allowed) {
      if (stopPublishing) {
        break;
      }
      const m = ReminderService.findMedicine(medicines, slot.medicineId);
      if (m === null) {
        continue;
      }
      const plan = buildReminderPlan(m.expiryDay, today, settings, nowMinutes, m.firstReminded);
      const request = slot.isFirst && plan.firstImmediate ?
        ReminderService.buildImmediateRequest(m, settings, nowMs) :
        ReminderService.buildCalendarRequest(m, slot.isFirst, settings);
      const result = await ReminderService.tryPublish(request);
      if (result.reminderId > 0) {
        if (slot.isFirst) {
          m.reminderT7 = result.reminderId;
          m.firstDueAt = plan.firstImmediate ? ReminderService.immediateTargetAt(nowMs) :
            ReminderService.targetAtForFirst(m, settings);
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
