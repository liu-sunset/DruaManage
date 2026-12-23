import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { relationalStore } from '@kit.ArkData';
import { notificationManager } from '@kit.NotificationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { DbHelper } from '../db/DbHelper';
import { MedicationReminderSlot, MedicationToday } from '../model/Medication';
import {
  buildMedicationSlots,
  localDayKey,
  nextSlotOccurrence,
  planCompleted
} from '../common/MedicationRules';
import {
  countTrackedValidReminders,
  isMedicationNotificationId,
  medicationPublishFailureMessage,
  medicationNotificationId,
  MAX_AGENT_REMINDERS
} from '../common/ReminderOwnership';
import { MedicationService } from './MedicationService';
import { ReminderMutationLock } from '../common/ReminderMutationLock';

const DOMAIN = 0x0000;
const TAG = 'MedicationReminder';
const BUNDLE_NAME = 'com.example.druamanage';
const ABILITY_NAME = 'EntryAbility';

class AgentPublishResult {
  reminderId: number = 0;
  errorCode: number = 0;

  constructor(reminderId: number, errorCode: number) {
    this.reminderId = reminderId;
    this.errorCode = errorCode;
  }
}

export class MedicationReminderService {
  static lastError: string = '';
  private static queue: Promise<void> = Promise.resolve();

  static getReminderCount(): number {
    return buildMedicationSlots(0).length;
  }

  static async readSlots(): Promise<MedicationReminderSlot[]> {
    const store = await DbHelper.getStore();
    const rs = await store.querySql(
      'SELECT id, plan_id, slot_minutes, notification_id, system_reminder_id FROM medication_reminder_slot ' +
        'ORDER BY plan_id ASC, slot_minutes ASC');
    const rows: MedicationReminderSlot[] = [];
    while (rs.goToNextRow()) {
      const row = new MedicationReminderSlot();
      row.id = rs.getLong(rs.getColumnIndex('id'));
      row.planId = rs.getLong(rs.getColumnIndex('plan_id'));
      row.slotMinutes = rs.getLong(rs.getColumnIndex('slot_minutes'));
      row.notificationId = rs.getLong(rs.getColumnIndex('notification_id'));
      row.systemReminderId = rs.getLong(rs.getColumnIndex('system_reminder_id'));
      rows.push(row);
    }
    rs.close();
    return rows;
  }

  private static async insertSlot(planId: number, slotMinutes: number): Promise<MedicationReminderSlot> {
    const store = await DbHelper.getStore();
    const bucket: relationalStore.ValuesBucket = {
      'plan_id': planId,
      'slot_minutes': slotMinutes,
      'notification_id': -Date.now(),
      'system_reminder_id': 0
    };
    const id = await store.insert('medication_reminder_slot', bucket);
    const notificationId = medicationNotificationId(id);
    await store.executeSql('UPDATE medication_reminder_slot SET notification_id = ? WHERE id = ?',
      [notificationId, id]);
    const slot = new MedicationReminderSlot();
    slot.id = id;
    slot.planId = planId;
    slot.slotMinutes = slotMinutes;
    slot.notificationId = notificationId;
    return slot;
  }

  private static async deleteSlot(id: number): Promise<void> {
    const store = await DbHelper.getStore();
    await store.executeSql('DELETE FROM medication_reminder_slot WHERE id = ?', [id]);
  }

  private static async setSlotSystemId(id: number, systemReminderId: number): Promise<void> {
    const store = await DbHelper.getStore();
    await store.executeSql('UPDATE medication_reminder_slot SET system_reminder_id = ? WHERE id = ?',
      [systemReminderId, id]);
  }

  private static async tryPublish(planId: number, slot: MedicationReminderSlot): Promise<AgentPublishResult> {
    try {
      const now = new Date();
      const first = nextSlotOccurrence(now, slot.slotMinutes);
      // addExcludeDate only applies to periodic calendar reminders, not alarm reminders.
      const request: reminderAgentManager.ReminderRequestCalendar = {
        reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
        dateTime: {
          year: first.getFullYear(),
          month: first.getMonth() + 1,
          day: first.getDate(),
          hour: Math.floor(slot.slotMinutes / 60),
          minute: slot.slotMinutes % 60,
          second: 0
        },
        daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
        title: '用药打卡提醒',
        content: '今天的用药计划还有未完成项，请打开应用逐项打卡。',
        expiredContent: '今天的用药计划还有未完成项，请打开应用逐项打卡。',
        wantAgent: {
          pkgName: BUNDLE_NAME,
          abilityName: ABILITY_NAME,
          parameters: { 'medicationPlanId': `${planId}` }
        },
        notificationId: slot.notificationId,
        slotType: notificationManager.SlotType.SERVICE_INFORMATION
      };
      const id = await reminderAgentManager.publishReminder(request);
      return new AgentPublishResult(id, 0);
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'publish medication reminder failed, code=%{public}d message=%{public}s',
        e.code, e.message);
      return new AgentPublishResult(0, e.code);
    }
  }

  private static async tryCancel(id: number): Promise<boolean> {
    if (id <= 0) {
      return true;
    }
    try {
      await reminderAgentManager.cancelReminder(id);
      return true;
    } catch (err) {
      const e = err as BusinessError;
      if (e.code === 1700003 || e.code === 1700004) {
        return true;
      }
      hilog.warn(DOMAIN, TAG, 'cancel medication reminder failed, code=%{public}d message=%{public}s',
        e.code, e.message);
      return false;
    }
  }

  static async validReminderIds(): Promise<number[]> {
    const valid = await reminderAgentManager.getAllValidReminders();
    const ids: number[] = [];
    for (const info of valid) {
      ids.push(info.reminderId);
    }
    return ids;
  }

  static async checkCapacity(planId: number, timeMinutes: number, now: Date): Promise<void> {
    const valid = await reminderAgentManager.getAllValidReminders();
    const slots = await MedicationReminderService.readSlots();
    const validIds: number[] = [];
    for (const info of valid) {
      validIds.push(info.reminderId);
    }
    const trackedIds: number[] = [];
    for (const slot of slots) {
      if (slot.planId === planId && slot.systemReminderId > 0) {
        trackedIds.push(slot.systemReminderId);
      }
    }
    // Only a reminder that is still valid can be replaced for free. A stale stored ID or a failed
    // publish for this plan does not consume quota and must not be subtracted from the current usage.
    const replacing = countTrackedValidReminders(validIds, trackedIds);
    const needed = buildMedicationSlots(timeMinutes).length;
    const available = MAX_AGENT_REMINDERS - (valid.length - replacing);
    if (needed > available) {
      const shortfall = needed - Math.max(0, available);
      throw new Error(`该时间需要 ${needed} 条系统提醒，当前可用 ${Math.max(0, available)} 条，还差 ${shortfall} 条。` +
        `请调晚提醒时间或删除不再需要的计划。`);
    }
  }

  static reconcile(): Promise<void> {
    const run = async (): Promise<void> => {
      await ReminderMutationLock.run(async (): Promise<void> => {
        try {
          MedicationReminderService.lastError = '';
          await MedicationReminderService.reconcileOnce();
        } catch (err) {
          const e = err as BusinessError;
          MedicationReminderService.lastError = '用药提醒同步失败，请点击重试';
          hilog.error(DOMAIN, TAG, 'medication reminder reconcile failed, code=%{public}d message=%{public}s',
            e.code, e.message);
        }
      });
    };
    const next = MedicationReminderService.queue.then(run, run);
    MedicationReminderService.queue = next.then((): void => {}, (): void => {});
    return next;
  }

  private static async reconcileOnce(): Promise<void> {
    const now = new Date();
    const todayKey = localDayKey(now);
    const today = await MedicationService.getToday(todayKey);
    const stored = await MedicationReminderService.readSlots();
    const valid = await reminderAgentManager.getAllValidReminders();
    const validIds: number[] = [];
    for (const info of valid) {
      validIds.push(info.reminderId);
    }
    let hadFailure = false;

    for (const slot of stored) {
      let planExists = false;
      for (const plan of today.plans) {
        if (plan.id === slot.planId) {
          planExists = true;
          break;
        }
      }
      if (!planExists) {
        const cancelled = await MedicationReminderService.tryCancel(slot.systemReminderId);
        if (cancelled) {
          await MedicationReminderService.deleteSlot(slot.id);
        } else {
          hadFailure = true;
        }
      }
    }

    for (const plan of today.plans) {
      const allPlanSlots = buildMedicationSlots(plan.timeMinutes);
      const existing: MedicationReminderSlot[] = [];
      for (const slot of stored) {
        if (slot.planId !== plan.id) {
          continue;
        }
        if (!allPlanSlots.includes(slot.slotMinutes)) {
          const cancelled = await MedicationReminderService.tryCancel(slot.systemReminderId);
          if (cancelled) {
            await MedicationReminderService.deleteSlot(slot.id);
          } else {
            hadFailure = true;
          }
          continue;
        }
        existing.push(slot);
      }
      // Every time-of-day is one daily series. Slots before now start tomorrow, so no reopen is needed.
      for (const minutes of allPlanSlots) {
        let found: MedicationReminderSlot | null = null;
        for (const slot of existing) {
          if (slot.slotMinutes === minutes) {
            found = slot;
            break;
          }
        }
        if (found === null) {
          found = await MedicationReminderService.insertSlot(plan.id, minutes);
          existing.push(found);
        }
        if (found.systemReminderId <= 0 || !validIds.includes(found.systemReminderId)) {
          // A publish may have succeeded just before the app was killed. Adopt that system reminder
          // by its plan-owned notificationId instead of publishing a duplicate.
          let existingReminderId = 0;
          for (const info of valid) {
            if (info.reminderReq.notificationId === found.notificationId) {
              existingReminderId = info.reminderId;
              break;
            }
          }
          if (existingReminderId > 0) {
            found.systemReminderId = existingReminderId;
            if (!validIds.includes(existingReminderId)) {
              validIds.push(existingReminderId);
            }
            await MedicationReminderService.setSlotSystemId(found.id, existingReminderId);
          } else {
            if (found.systemReminderId > 0) {
              await MedicationReminderService.tryCancel(found.systemReminderId);
            }
            const published = await MedicationReminderService.tryPublish(plan.id, found);
            if (published.reminderId > 0) {
              found.systemReminderId = published.reminderId;
              validIds.push(published.reminderId);
              await MedicationReminderService.setSlotSystemId(found.id, published.reminderId);
            } else {
              hadFailure = true;
              found.systemReminderId = 0;
              await MedicationReminderService.setSlotSystemId(found.id, 0);
              MedicationReminderService.lastError =
                medicationPublishFailureMessage(published.errorCode, validIds.length, MAX_AGENT_REMINDERS);
            }
          }
        }
        if (found.systemReminderId > 0) {
          if (plan.completed) {
            if (!await MedicationReminderService.tryExclude(found.systemReminderId, now)) {
              hadFailure = true;
            }
          } else {
            if (!await MedicationReminderService.tryClearExclusions(found.systemReminderId)) {
              hadFailure = true;
            }
          }
        }
      }
    }

    // Orphaned medication reminders are only those in our notification ID range.
    const allSlots = await MedicationReminderService.readSlots();
    const trackedNotificationIds: number[] = [];
    for (const slot of allSlots) {
      trackedNotificationIds.push(slot.notificationId);
    }
    for (const info of valid) {
      const notificationId = info.reminderReq.notificationId === undefined ? 0 : info.reminderReq.notificationId;
      if (isMedicationNotificationId(notificationId) && !trackedNotificationIds.includes(notificationId)) {
        await MedicationReminderService.tryCancel(info.reminderId);
      }
    }
    if (hadFailure && MedicationReminderService.lastError.length === 0) {
      MedicationReminderService.lastError = '用药提醒同步未完成，请检查通知权限后重试';
    }
  }

  private static async tryExclude(reminderId: number, day: Date): Promise<boolean> {
    try {
      await reminderAgentManager.addExcludeDate(reminderId, day);
      return true;
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'addExcludeDate failed, code=%{public}d message=%{public}s', e.code, e.message);
      return false;
    }
  }

  private static async tryClearExclusions(reminderId: number): Promise<boolean> {
    try {
      await reminderAgentManager.deleteExcludeDates(reminderId);
      return true;
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'deleteExcludeDates failed, code=%{public}d message=%{public}s', e.code, e.message);
      return false;
    }
  }

  static async pendingSummary(): Promise<string> {
    const today: MedicationToday = await MedicationService.getToday(localDayKey(new Date()));
    if (today.totalCount === 0) {
      return '还没有用药计划';
    }
    return `已完成 ${today.completedCount}/${today.totalCount} 项`;
  }
}
