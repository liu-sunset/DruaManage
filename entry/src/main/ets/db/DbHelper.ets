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
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)`;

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
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_medicine_expiry ON medicine(expiry_day)');
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_medicine_handled ON medicine(handled)');
    return store;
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
