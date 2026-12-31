import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { AsyncSingleton } from '../common/AsyncSingleton';

const DB_NAME = 'medicine.db';

const CREATE_TABLE = `CREATE TABLE IF NOT EXISTS medicine (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  spec TEXT,
  quantity INTEGER,
  batch_no TEXT,
  expiry_day INTEGER NOT NULL,
  handled INTEGER NOT NULL DEFAULT 0,
  reminder_t7 INTEGER,
  reminder_t0 INTEGER,
  first_reminded INTEGER NOT NULL DEFAULT 0,
  package_type INTEGER NOT NULL DEFAULT 0,
  first_due_at INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)`;

const CREATE_MEDICATION_TABLES = [
  `CREATE TABLE IF NOT EXISTS medication_plan (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL DEFAULT '',
    time_minutes INTEGER NOT NULL,
    deleted_at INTEGER,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )`,
  `CREATE TABLE IF NOT EXISTS medication_plan_item (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    plan_id INTEGER NOT NULL,
    text TEXT NOT NULL,
    position INTEGER NOT NULL,
    deleted_at INTEGER,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )`,
  `CREATE TABLE IF NOT EXISTS medication_checkin (
    plan_id INTEGER NOT NULL,
    item_id INTEGER NOT NULL,
    day_key TEXT NOT NULL,
    status INTEGER NOT NULL,
    updated_at INTEGER NOT NULL,
    PRIMARY KEY (plan_id, item_id, day_key)
  )`,
  `CREATE TABLE IF NOT EXISTS medication_reminder_slot (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    plan_id INTEGER NOT NULL,
    slot_minutes INTEGER NOT NULL,
    notification_id INTEGER NOT NULL UNIQUE,
    system_reminder_id INTEGER,
    UNIQUE (plan_id, slot_minutes)
  )`,
  'CREATE INDEX IF NOT EXISTS idx_med_plan_active ON medication_plan(deleted_at, time_minutes)',
  'CREATE INDEX IF NOT EXISTS idx_med_item_plan ON medication_plan_item(plan_id, deleted_at, position)',
  'CREATE INDEX IF NOT EXISTS idx_med_checkin_day ON medication_checkin(day_key, plan_id)',
  'CREATE INDEX IF NOT EXISTS idx_med_slot_plan ON medication_reminder_slot(plan_id)'
];

export class DbHelper {
  private static readonly database: AsyncSingleton<relationalStore.RdbStore> =
    new AsyncSingleton<relationalStore.RdbStore>('DbHelper');

  static async init(context: common.Context): Promise<void> {
    await DbHelper.database.getOrInit(() => DbHelper.open(context));
  }

  static async getStore(): Promise<relationalStore.RdbStore> {
    return await DbHelper.database.get();
  }

  private static async open(context: common.Context): Promise<relationalStore.RdbStore> {
    const config: relationalStore.StoreConfig = {
      name: DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };
    const store = await relationalStore.getRdbStore(context, config);
    await store.executeSql(CREATE_TABLE);
    await DbHelper.ensureFirstRemindedColumn(store);
    await DbHelper.ensureFirstDueAtColumn(store);
    await DbHelper.ensureColumn(store, 'package_type',
      "ALTER TABLE medicine ADD COLUMN package_type INTEGER NOT NULL DEFAULT 0");
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_medicine_expiry ON medicine(expiry_day)');
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_medicine_handled ON medicine(handled)');
    for (const sql of CREATE_MEDICATION_TABLES) {
      await store.executeSql(sql);
    }
    return store;
  }

  private static async ensureFirstRemindedColumn(store: relationalStore.RdbStore): Promise<void> {
    await DbHelper.ensureColumn(store, 'first_reminded',
      "ALTER TABLE medicine ADD COLUMN first_reminded INTEGER NOT NULL DEFAULT 0");
  }

  private static async ensureFirstDueAtColumn(store: relationalStore.RdbStore): Promise<void> {
    await DbHelper.ensureColumn(store, 'first_due_at',
      "ALTER TABLE medicine ADD COLUMN first_due_at INTEGER NOT NULL DEFAULT 0");
  }

  private static async ensureColumn(store: relationalStore.RdbStore, column: string, sql: string): Promise<void> {
    const rs = await store.querySql('PRAGMA table_info(medicine)');
    let found = false;
    while (rs.goToNextRow()) {
      const nameIndex = rs.getColumnIndex('name');
      if (nameIndex >= 0 && rs.getString(nameIndex) === column) {
        found = true;
        break;
      }
    }
    rs.close();
    if (!found) {
      await store.executeSql(sql);
    }
  }
}
