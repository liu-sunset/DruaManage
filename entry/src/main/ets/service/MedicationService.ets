import { relationalStore } from '@kit.ArkData';
import { DbHelper } from '../db/DbHelper';
import {
  MAX_MEDICATION_ITEM_LENGTH,
  MAX_MEDICATION_ITEMS,
  normalizePlanName,
  planCompleted,
  validatePlanName
} from '../common/MedicationRules';
import {
  MedicationCheckIn,
  MedicationCheckStatus,
  MedicationDayItem,
  MedicationDayPlan,
  MedicationPlan,
  MedicationPlanItem,
  MedicationToday
} from '../model/Medication';

export class MedicationService {
  private static async loadItems(planId: number): Promise<MedicationPlanItem[]> {
    const store = await DbHelper.getStore();
    const rs = await store.querySql(
      'SELECT id, plan_id, text, position, created_at, updated_at FROM medication_plan_item ' +
        'WHERE plan_id = ? AND deleted_at IS NULL ORDER BY position ASC, id ASC', [planId]);
    const items: MedicationPlanItem[] = [];
    while (rs.goToNextRow()) {
      const item = new MedicationPlanItem();
      item.id = rs.getLong(rs.getColumnIndex('id'));
      item.planId = rs.getLong(rs.getColumnIndex('plan_id'));
      item.text = rs.getString(rs.getColumnIndex('text'));
      item.position = rs.getLong(rs.getColumnIndex('position'));
      item.createdAt = rs.getLong(rs.getColumnIndex('created_at'));
      item.updatedAt = rs.getLong(rs.getColumnIndex('updated_at'));
      items.push(item);
    }
    rs.close();
    return items;
  }

  private static async readPlan(rs: relationalStore.ResultSet): Promise<MedicationPlan> {
    const plan = new MedicationPlan();
    plan.id = rs.getLong(rs.getColumnIndex('id'));
    plan.timeMinutes = rs.getLong(rs.getColumnIndex('time_minutes'));
    plan.name = normalizePlanName(rs.getString(rs.getColumnIndex('name')), plan.timeMinutes);
    plan.createdAt = rs.getLong(rs.getColumnIndex('created_at'));
    plan.updatedAt = rs.getLong(rs.getColumnIndex('updated_at'));
    return plan;
  }

  static async listPlans(): Promise<MedicationPlan[]> {
    const store = await DbHelper.getStore();
    const rs = await store.querySql(
      'SELECT id, name, time_minutes, created_at, updated_at FROM medication_plan ' +
        'WHERE deleted_at IS NULL ORDER BY time_minutes ASC, id ASC');
    const plans: MedicationPlan[] = [];
    while (rs.goToNextRow()) {
      plans.push(await MedicationService.readPlan(rs));
    }
    rs.close();
    return plans;
  }

  static async getPlan(id: number): Promise<MedicationPlan | null> {
    if (id <= 0) {
      return null;
    }
    const store = await DbHelper.getStore();
    const rs = await store.querySql(
      'SELECT id, name, time_minutes, created_at, updated_at FROM medication_plan ' +
        'WHERE id = ? AND deleted_at IS NULL', [id]);
    const found = rs.goToNextRow();
    let plan: MedicationPlan | null = null;
    if (found) {
      plan = await MedicationService.readPlan(rs);
    }
    rs.close();
    return plan;
  }

  static async getPlanItems(planId: number): Promise<MedicationPlanItem[]> {
    return MedicationService.loadItems(planId);
  }

  static async savePlan(id: number, name: string, timeMinutes: number,
    itemTexts: string[]): Promise<number> {
    const nameError = validatePlanName(name);
    if (nameError.length > 0) {
      throw new Error(nameError);
    }
    if (!Number.isInteger(timeMinutes) || timeMinutes < 0 || timeMinutes >= 1440) {
      throw new Error('请选择有效的提醒时间');
    }
    if (itemTexts.length === 0) {
      throw new Error('请至少添加一种药');
    }
    if (itemTexts.length > MAX_MEDICATION_ITEMS) {
      throw new Error(`一个计划最多 ${MAX_MEDICATION_ITEMS} 项`);
    }
    const seen: string[] = [];
    for (const text of itemTexts) {
      const trimmed = text.trim();
      if (trimmed.length === 0) {
        throw new Error('药品条目不能为空');
      }
      if (trimmed.length > MAX_MEDICATION_ITEM_LENGTH) {
        throw new Error(`每种药最多 ${MAX_MEDICATION_ITEM_LENGTH} 个字符`);
      }
      if (seen.includes(trimmed)) {
        throw new Error(`药品条目重复：${trimmed}`);
      }
      seen.push(trimmed);
    }
    if (id !== 0 && await MedicationService.getPlan(id) === null) {
      throw new Error('用药计划不存在或已删除');
    }
    const store = await DbHelper.getStore();
    const now = Date.now();
    const displayName = normalizePlanName(name, timeMinutes);
    const oldItems = id === 0 ? [] : await MedicationService.loadItems(id);
    store.beginTransaction();
    try {
      let planId = id;
      if (planId === 0) {
        const bucket: relationalStore.ValuesBucket = {
          'name': displayName,
          'time_minutes': timeMinutes,
          'created_at': now,
          'updated_at': now
        };
        planId = await store.insert('medication_plan', bucket);
      } else {
        await store.executeSql(
          'UPDATE medication_plan SET name = ?, time_minutes = ?, updated_at = ? WHERE id = ?',
          [displayName, timeMinutes, now, planId]);
      }
      const retained: number[] = [];
      for (let i = 0; i < seen.length; i++) {
        let existing: MedicationPlanItem | null = null;
        for (const old of oldItems) {
          if (old.text === seen[i]) {
            existing = old;
            break;
          }
        }
        if (existing !== null) {
          retained.push(existing.id);
          const bucket: relationalStore.ValuesBucket = {
            'text': seen[i],
            'position': i,
            'updated_at': now
          };
          const predicates = new relationalStore.RdbPredicates('medication_plan_item');
          predicates.equalTo('id', existing.id);
          await store.update(bucket, predicates);
        } else {
          const bucket: relationalStore.ValuesBucket = {
            'plan_id': planId,
            'text': seen[i],
            'position': i,
            'created_at': now,
            'updated_at': now
          };
          const newId = await store.insert('medication_plan_item', bucket);
          retained.push(newId);
        }
      }
      for (const old of oldItems) {
        if (!retained.includes(old.id)) {
          await store.executeSql(
            'UPDATE medication_plan_item SET deleted_at = ?, updated_at = ? WHERE id = ?',
            [now, now, old.id]);
        }
      }
      store.commit();
      return planId;
    } catch (error) {
      store.rollBack();
      throw new Error((error as Error).message);
    }
  }

  static async deletePlan(id: number): Promise<void> {
    const now = Date.now();
    const store = await DbHelper.getStore();
    store.beginTransaction();
    try {
      await store.executeSql(
        'UPDATE medication_plan_item SET deleted_at = ?, updated_at = ? WHERE plan_id = ? AND deleted_at IS NULL',
        [now, now, id]);
      await store.executeSql(
        'UPDATE medication_plan SET deleted_at = ?, updated_at = ? WHERE id = ? AND deleted_at IS NULL',
        [now, now, id]);
      store.commit();
    } catch (error) {
      store.rollBack();
      throw new Error((error as Error).message);
    }
  }

  private static async readDayCheckins(dayKey: string): Promise<MedicationCheckIn[]> {
    const store = await DbHelper.getStore();
    const rs = await store.querySql(
      'SELECT plan_id, item_id, day_key, status, updated_at FROM medication_checkin WHERE day_key = ?',
      [dayKey]);
    const rows: MedicationCheckIn[] = [];
    while (rs.goToNextRow()) {
      const row = new MedicationCheckIn();
      row.planId = rs.getLong(rs.getColumnIndex('plan_id'));
      row.itemId = rs.getLong(rs.getColumnIndex('item_id'));
      row.dayKey = rs.getString(rs.getColumnIndex('day_key'));
      row.status = rs.getLong(rs.getColumnIndex('status')) as MedicationCheckStatus;
      row.updatedAt = rs.getLong(rs.getColumnIndex('updated_at'));
      rows.push(row);
    }
    rs.close();
    return rows;
  }

  static async getToday(dayKey: string): Promise<MedicationToday> {
    const result = new MedicationToday();
    result.dayKey = dayKey;
    const plans = await MedicationService.listPlans();
    const checkins = await MedicationService.readDayCheckins(dayKey);
    for (const plan of plans) {
      const dayPlan = new MedicationDayPlan();
      dayPlan.id = plan.id;
      dayPlan.name = plan.name;
      dayPlan.timeMinutes = plan.timeMinutes;
      const items = await MedicationService.loadItems(plan.id);
      for (const item of items) {
        const dayItem = new MedicationDayItem();
        dayItem.id = item.id;
        dayItem.planId = item.planId;
        dayItem.text = item.text;
        dayItem.position = item.position;
        for (const checkin of checkins) {
          if (checkin.planId === item.planId && checkin.itemId === item.id) {
            dayItem.status = checkin.status;
            break;
          }
        }
        dayPlan.items.push(dayItem);
        if (dayItem.status === MedicationCheckStatus.TAKEN) {
          dayPlan.takenCount++;
          result.completedCount++;
        } else if (dayItem.status === MedicationCheckStatus.SKIPPED) {
          dayPlan.skippedCount++;
          result.completedCount++;
        } else {
          dayPlan.pendingCount++;
          result.pendingCount++;
        }
        result.totalCount++;
      }
      dayPlan.completed = planCompleted(dayPlan);
      result.plans.push(dayPlan);
    }
    return result;
  }

  static async setCheckin(planId: number, itemId: number, dayKey: string,
    status: MedicationCheckStatus): Promise<void> {
    if (status !== MedicationCheckStatus.TAKEN && status !== MedicationCheckStatus.SKIPPED) {
      throw new Error('无效的打卡状态');
    }
    if (dayKey.length !== 10) {
      throw new Error('无效的打卡日期');
    }
    if (await MedicationService.getPlan(planId) === null) {
      throw new Error('用药计划不存在或已删除');
    }
    const items = await MedicationService.loadItems(planId);
    let found = false;
    for (const item of items) {
      if (item.id === itemId) {
        found = true;
        break;
      }
    }
    if (!found) {
      throw new Error('药品条目不存在或已删除');
    }
    const store = await DbHelper.getStore();
    await store.executeSql(
      'INSERT INTO medication_checkin(plan_id, item_id, day_key, status, updated_at) VALUES (?, ?, ?, ?, ?) ' +
        'ON CONFLICT(plan_id, item_id, day_key) DO UPDATE SET status = excluded.status, updated_at = excluded.updated_at',
      [planId, itemId, dayKey, status, Date.now()]);
  }

  static async clearCheckin(planId: number, itemId: number, dayKey: string): Promise<void> {
    const store = await DbHelper.getStore();
    await store.executeSql(
      'DELETE FROM medication_checkin WHERE plan_id = ? AND item_id = ? AND day_key = ?',
      [planId, itemId, dayKey]);
  }

  static async getCheckins(): Promise<MedicationCheckIn[]> {
    const store = await DbHelper.getStore();
    const rs = await store.querySql(
      'SELECT plan_id, item_id, day_key, status, updated_at FROM medication_checkin');
    const rows: MedicationCheckIn[] = [];
    while (rs.goToNextRow()) {
      const row = new MedicationCheckIn();
      row.planId = rs.getLong(rs.getColumnIndex('plan_id'));
      row.itemId = rs.getLong(rs.getColumnIndex('item_id'));
      row.dayKey = rs.getString(rs.getColumnIndex('day_key'));
      row.status = rs.getLong(rs.getColumnIndex('status')) as MedicationCheckStatus;
      row.updatedAt = rs.getLong(rs.getColumnIndex('updated_at'));
      rows.push(row);
    }
    rs.close();
    return rows;
  }
}
