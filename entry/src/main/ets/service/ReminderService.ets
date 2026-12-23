import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { wantAgent } from '@kit.AbilityKit';
import { Medicine } from '../model/Medicine';
import { ReminderSettings } from '../model/ReminderSettings';
import { MedicineService } from './MedicineService';
import { ReminderSettingsService } from './ReminderSettingsService';
import { buildReminderPlan, isFirstReminderDue } from '../common/ReminderPlan';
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
  private static forceRebuild: boolean = false;

  private static notificationId(medicineId: number, isFirst: boolean): number {
    return medicineId * 2 + (isFirst ? 0 : 1);
  }

  private static dateTimeFor(epochDay: number, hour: number, minute: number): reminderAgentManager.LocalDateTime {
    const d = new Date(epochDay * MS_PER_DAY);
    return {
      year: d.getUTCFullYear(),
      month: d.getUTCMonth() + 1,
      day: d.getUTCDate(),
      hour: hour,
      minute: minute,
      second: 0
    };
  }

  private static buildCalendarRequest(m: Medicine, isFirst: boolean,
    settings: ReminderSettings): reminderAgentManager.ReminderRequestCalendar {
    const targetDay = isFirst ? m.expiryDay - settings.advanceDays : m.expiryDay;
    const title = isFirst ? '药品即将过期' : '药品今天到期';
    const content = isFirst ?
      `${m.name} 还有 ${settings.advanceDays} 天到期，请及时购买新药` :
      `${m.name} 今天到期，请检查是否已购新药`;
    return {
      reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
      dateTime: ReminderService.dateTimeFor(targetDay, settings.hour, settings.minute),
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

  private static async tryNotifyImmediate(m: Medicine): Promise<PublishResult> {
    try {
      const diff = diffDays(m.expiryDay);
      const title = diff <= 0 ? '药品今天到期' : '药品即将过期';
      const content = diff <= 0 ?
        `${m.name} 今天到期，请检查是否已购新药` :
        `${m.name} 还有 ${diff} 天到期，请及时购买新药`;
      const notificationId = ReminderService.notificationId(m.id, true);
      const agentInfo: wantAgent.WantAgentInfo = {
        wants: [{
          bundleName: BUNDLE_NAME,
          abilityName: ABILITY_NAME,
          parameters: { 'medicineId': `${m.id}` }
        }],
        operationType: wantAgent.OperationType.START_ABILITY,
        requestCode: notificationId,
        wantAgentFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
      };
      const agent = await wantAgent.getWantAgent(agentInfo);
      const request: notificationManager.NotificationRequest = {
        id: notificationId,
        notificationSlotType: notificationManager.SlotType.SOCIAL_COMMUNICATION,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: {
            title: title,
            text: content
          }
        },
        wantAgent: agent
      };
      await notificationManager.publish(request);
      return new PublishResult(0, 0);
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'publish immediate notification failed, code=%{public}d message=%{public}s',
        e.code, e.message);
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

  static async applyFor(m: Medicine): Promise<Medicine> {
    await ReminderService.tryCancel(m.reminderT7);
    await ReminderService.tryCancel(m.reminderT0);
    m.reminderT7 = 0;
    m.reminderT0 = 0;
    const today = todayEpochDay();
    const nowMinutes = minutesOfDay();
    const settings = ReminderSettingsService.get();
    const plan = buildReminderPlan(m.expiryDay, today, settings, nowMinutes, m.firstReminded);
    let quotaExceeded = false;
    if (plan.first) {
      if (plan.firstImmediate) {
        const immediate = await ReminderService.tryNotifyImmediate(m);
        if (immediate.errorCode === 0) {
          m.firstReminded = true;
        }
      } else {
        const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, true, settings));
        m.reminderT7 = result.reminderId;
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
    const nowMinutes = minutesOfDay(now);
    const settings = ReminderSettingsService.get();
    const medicines = await MedicineService.list(false);
    const dirtyIds: number[] = [];

    const valid = await reminderAgentManager.getAllValidReminders();
    const validIds: number[] = [];
    for (const info of valid) {
      validIds.push(info.reminderId);
    }

    for (const m of medicines) {
      if (m.reminderT7 > 0) {
        if (!validIds.includes(m.reminderT7)) {
          await ReminderService.tryCancel(m.reminderT7);
          m.reminderT7 = 0;
          ReminderService.markDirty(m.id, dirtyIds);
          if (!m.firstReminded && isFirstReminderDue(m.expiryDay, today, settings, nowMinutes)) {
            m.firstReminded = true;
          }
        } else if (m.firstReminded) {
          await ReminderService.tryCancel(m.reminderT7);
          m.reminderT7 = 0;
          ReminderService.markDirty(m.id, dirtyIds);
        }
      }
      if (m.reminderT0 > 0 && !validIds.includes(m.reminderT0)) {
        await ReminderService.tryCancel(m.reminderT0);
        m.reminderT0 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
    }

    for (const m of medicines) {
      const plan = buildReminderPlan(m.expiryDay, today, settings, nowMinutes, m.firstReminded);
      if (plan.first && plan.firstImmediate) {
        if (m.reminderT7 > 0) {
          await ReminderService.tryCancel(m.reminderT7);
          m.reminderT7 = 0;
          ReminderService.markDirty(m.id, dirtyIds);
        }
        if (!m.firstReminded) {
          const immediate = await ReminderService.tryNotifyImmediate(m);
          if (immediate.errorCode === 0) {
            m.firstReminded = true;
            ReminderService.markDirty(m.id, dirtyIds);
          }
        }
      } else if (!plan.first && m.reminderT7 > 0) {
        await ReminderService.tryCancel(m.reminderT7);
        m.reminderT7 = 0;
        ReminderService.markDirty(m.id, dirtyIds);
      }
    }

    const allowed = allocateReminderSlots(medicines, today, settings, nowMinutes, MAX_REMINDERS);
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

    for (const info of valid) {
      // Only expiry reminders belong to this reconciler. Medication reminders use a disjoint ID range.
      const notificationId = info.reminderReq.notificationId === undefined ? 0 : info.reminderReq.notificationId;
      if (isExpiryNotificationId(notificationId) &&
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
        const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, true, settings));
        if (result.reminderId > 0) {
          m.reminderT7 = result.reminderId;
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
    try {
      // Never cancelAllReminders: it would also wipe medication plans owned by another reconciler.
      const valid = await reminderAgentManager.getAllValidReminders();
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
    }
    for (const m of medicines) {
      await MedicineService.save(m);
    }

    for (const m of medicines) {
      const plan = buildReminderPlan(m.expiryDay, today, settings, minutesOfDay(now), m.firstReminded);
      if (plan.first && plan.firstImmediate && !m.firstReminded) {
        const immediate = await ReminderService.tryNotifyImmediate(m);
        if (immediate.errorCode === 0) {
          m.firstReminded = true;
        }
      }
    }

    const allowed = allocateReminderSlots(medicines, today, settings, minutesOfDay(now), MAX_REMINDERS);
    let stopPublishing = false;
    for (const slot of allowed) {
      if (stopPublishing) {
        break;
      }
      const m = ReminderService.findMedicine(medicines, slot.medicineId);
      if (m === null) {
        continue;
      }
      const result = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, slot.isFirst, settings));
      if (result.reminderId > 0) {
        if (slot.isFirst) {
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
