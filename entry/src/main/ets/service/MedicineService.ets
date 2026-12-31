import { relationalStore } from '@kit.ArkData';
import { Medicine } from '../model/Medicine';
import { DbHelper } from '../db/DbHelper';

export class MedicineService {
  private static readRow(rs: relationalStore.ResultSet): Medicine {
    const m = new Medicine();
    m.id = rs.getLong(rs.getColumnIndex('id'));
    m.name = rs.getString(rs.getColumnIndex('name'));
    m.packageType = rs.getLong(rs.getColumnIndex('package_type'));
    m.spec = rs.getString(rs.getColumnIndex('spec'));
    m.quantity = rs.getLong(rs.getColumnIndex('quantity'));
    m.batchNo = rs.getString(rs.getColumnIndex('batch_no'));
    m.expiryDay = rs.getLong(rs.getColumnIndex('expiry_day'));
    m.handled = rs.getLong(rs.getColumnIndex('handled')) !== 0;
    m.reminderT7 = rs.getLong(rs.getColumnIndex('reminder_t7'));
    m.reminderT0 = rs.getLong(rs.getColumnIndex('reminder_t0'));
    m.firstReminded = rs.getLong(rs.getColumnIndex('first_reminded')) !== 0;
    m.firstDueAt = rs.getLong(rs.getColumnIndex('first_due_at'));
    m.createdAt = rs.getLong(rs.getColumnIndex('created_at'));
    m.updatedAt = rs.getLong(rs.getColumnIndex('updated_at'));
    return m;
  }

  static async list(handled: boolean): Promise<Medicine[]> {
    const store = await DbHelper.getStore();
    const predicates = new relationalStore.RdbPredicates('medicine');
    predicates.equalTo('handled', handled ? 1 : 0);
    predicates.orderByAsc('expiry_day');
    const rs = await store.query(predicates);
    const result: Medicine[] = [];
    while (rs.goToNextRow()) {
      result.push(MedicineService.readRow(rs));
    }
    rs.close();
    return result;
  }

  static async get(id: number): Promise<Medicine | null> {
    const store = await DbHelper.getStore();
    const predicates = new relationalStore.RdbPredicates('medicine');
    predicates.equalTo('id', id);
    const rs = await store.query(predicates);
    if (!rs.goToNextRow()) {
      rs.close();
      return null;
    }
    const medicine = MedicineService.readRow(rs);
    rs.close();
    return medicine;
  }

  static async save(m: Medicine): Promise<number> {
    const store = await DbHelper.getStore();
    const now = Date.now();
    const bucket: relationalStore.ValuesBucket = {
      'name': m.name,
      'package_type': m.packageType,
      'spec': m.spec,
      'quantity': m.quantity,
      'batch_no': m.batchNo,
      'expiry_day': m.expiryDay,
      'handled': m.handled ? 1 : 0,
      'reminder_t7': m.reminderT7,
      'reminder_t0': m.reminderT0,
      'first_reminded': m.firstReminded ? 1 : 0,
      'first_due_at': m.firstDueAt,
      'updated_at': now
    };
    if (m.id === 0) {
      bucket['created_at'] = now;
      return store.insert('medicine', bucket);
    }
    const predicates = new relationalStore.RdbPredicates('medicine');
    predicates.equalTo('id', m.id);
    await store.update(bucket, predicates);
    return m.id;
  }

  static async setHandled(id: number, handled: boolean): Promise<void> {
    const store = await DbHelper.getStore();
    const bucket: relationalStore.ValuesBucket = {
      'handled': handled ? 1 : 0,
      'updated_at': Date.now()
    };
    const predicates = new relationalStore.RdbPredicates('medicine');
    predicates.equalTo('id', id);
    await store.update(bucket, predicates);
  }

  static async delete(id: number): Promise<void> {
    const store = await DbHelper.getStore();
    const predicates = new relationalStore.RdbPredicates('medicine');
    predicates.equalTo('id', id);
    await store.delete(predicates);
  }
}
