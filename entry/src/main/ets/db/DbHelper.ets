import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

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
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)`;

export class DbHelper {
  private static store: relationalStore.RdbStore | null = null;

  static async init(context: common.Context): Promise<void> {
    if (DbHelper.store !== null) {
      return;
    }
    const config: relationalStore.StoreConfig = {
      name: DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };
    const store = await relationalStore.getRdbStore(context, config);
    await store.executeSql(CREATE_TABLE);
    await DbHelper.ensureFirstRemindedColumn(store);
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_medicine_expiry ON medicine(expiry_day)');
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_medicine_handled ON medicine(handled)');
    DbHelper.store = store;
  }

  static async getStore(): Promise<relationalStore.RdbStore> {
    if (DbHelper.store === null) {
      throw new Error('DbHelper has not been initialized');
    }
    return DbHelper.store;
  }

  private static async ensureFirstRemindedColumn(store: relationalStore.RdbStore): Promise<void> {
    const rs = await store.querySql('PRAGMA table_info(medicine)');
    let found = false;
    while (rs.goToNextRow()) {
      const nameIndex = rs.getColumnIndex('name');
      if (nameIndex >= 0 && rs.getString(nameIndex) === 'first_reminded') {
        found = true;
        break;
      }
    }
    rs.close();
    if (!found) {
      await store.executeSql('ALTER TABLE medicine ADD COLUMN first_reminded INTEGER NOT NULL DEFAULT 0');
    }
  }
}
