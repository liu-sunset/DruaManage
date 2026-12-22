import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Medicine } from '../model/Medicine';
import { MedicineService } from './MedicineService';
import { buildReminderPlan } from '../common/ReminderPlan';

const DOMAIN = 0x0000;
const TAG = 'ReminderService';
const BUNDLE_NAME = 'com.example.druamanage';
const ABILITY_NAME = 'EntryAbility';
const MAX_REMINDERS = 30;
const MS_PER_DAY = 24 * 60 * 60 * 1000;

export class ReminderService {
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

  private static async tryPublish(req: reminderAgentManager.ReminderRequestCalendar): Promise<number> {
    try {
      return await reminderAgentManager.publishReminder(req);
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'publishReminder failed, code=%{public}d message=%{public}s', e.code, e.message);
      return 0;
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

  static async applyFor(m: Medicine): Promise<Medicine> {
    await ReminderService.tryCancel(m.reminderT7);
    await ReminderService.tryCancel(m.reminderT0);
    m.reminderT7 = 0;
    m.reminderT0 = 0;
    const plan = buildReminderPlan(m.expiryDay);
    if (plan.t7) {
      m.reminderT7 = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, true));
    }
    if (plan.t0) {
      m.reminderT0 = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, false));
    }
    return m;
  }

  static async cancelFor(m: Medicine): Promise<void> {
    await ReminderService.tryCancel(m.reminderT7);
    await ReminderService.tryCancel(m.reminderT0);
    m.reminderT7 = 0;
    m.reminderT0 = 0;
  }

  static async reconcile(): Promise<void> {
    try {
      let medicines = await MedicineService.list(false);
      for (const m of medicines) {
        const plan = buildReminderPlan(m.expiryDay);
        let changed = false;
        if (m.reminderT7 > 0 && !plan.t7) {
          await ReminderService.tryCancel(m.reminderT7);
          m.reminderT7 = 0;
          changed = true;
        }
        if (m.reminderT0 > 0 && !plan.t0) {
          await ReminderService.tryCancel(m.reminderT0);
          m.reminderT0 = 0;
          changed = true;
        }
        if (changed) {
          await MedicineService.save(m);
        }
      }

      medicines = await MedicineService.list(false);
      const knownIds: number[] = [];
      for (const m of medicines) {
        if (m.reminderT7 > 0) {
          knownIds.push(m.reminderT7);
        }
        if (m.reminderT0 > 0) {
          knownIds.push(m.reminderT0);
        }
      }

      const valid = await reminderAgentManager.getAllValidReminders();
      let keptCount = 0;
      for (const info of valid) {
        if (knownIds.includes(info.reminderId)) {
          keptCount++;
        } else {
          await ReminderService.tryCancel(info.reminderId);
        }
      }

      let budget = MAX_REMINDERS - keptCount;
      for (const m of medicines) {
        const plan = buildReminderPlan(m.expiryDay);
        let changed = false;
        if (plan.t7 && m.reminderT7 === 0 && budget > 0) {
          m.reminderT7 = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, true));
          if (m.reminderT7 > 0) {
            budget--;
          }
          changed = true;
        }
        if (plan.t0 && m.reminderT0 === 0 && budget > 0) {
          m.reminderT0 = await ReminderService.tryPublish(ReminderService.buildCalendarRequest(m, false));
          if (m.reminderT0 > 0) {
            budget--;
          }
          changed = true;
        }
        if (changed) {
          await MedicineService.save(m);
        }
      }
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, TAG, 'reconcile failed, code=%{public}d message=%{public}s', e.code, e.message);
    }
  }
}
