import { relationalStore } from '@kit.ArkData';
import type { Context } from '@kit.AbilityKit';
import { KeyValueType } from '../preferences/KeyValueStore';

export const KEY_VALUE_DATABASE_NAME = 'signal-key-value.db';

export interface KeyValueRow {
  key: string;
  value: string;
  type: KeyValueType;
}

const CREATE_TABLE =
  'CREATE TABLE IF NOT EXISTS key_value (_id INTEGER PRIMARY KEY AUTOINCREMENT, key TEXT UNIQUE, value TEXT, type INTEGER)';

export class KeyValueDatabase {
  private static instance: KeyValueDatabase | undefined;
  private readonly pending: KeyValueRow[] = [];

  private   readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  static async getInstance(context: Context): Promise<KeyValueDatabase> {
    if (KeyValueDatabase.instance !== undefined) {
      return KeyValueDatabase.instance;
    }
    const config: relationalStore.StoreConfig = {
      name: KEY_VALUE_DATABASE_NAME,
      securityLevel: relationalStore.SecurityLevel.S1,
    };
    const store = await relationalStore.getRdbStore(context, config);
    await store.executeSql(CREATE_TABLE);
    KeyValueDatabase.instance = new KeyValueDatabase(store);
    return KeyValueDatabase.instance;
  }

  async loadAll(): Promise<KeyValueRow[]> {
    const rows: KeyValueRow[] = [];
    const result = await this.store.querySql('SELECT key, value, type FROM key_value');
    try {
      while (result.goToNextRow()) {
        rows.push({
          key: result.getString(result.getColumnIndex('key')),
          value: result.getString(result.getColumnIndex('value')),
          type: result.getLong(result.getColumnIndex('type')) as KeyValueType,
        });
      }
    } finally {
      result.close();
    }
    return rows;
  }

  async put(key: string, value: string, type: KeyValueType): Promise<void> {
    this.pending.push({ key, value, type });
    const sql = 'INSERT OR REPLACE INTO key_value (key, value, type) VALUES (?, ?, ?)';
    await this.store.executeSql(sql, [key, value, type]);
  }

  async flush(): Promise<void> {
    this.pending.length = 0;
  }

  async remove(key: string): Promise<void> {
    await this.store.executeSql('DELETE FROM key_value WHERE key = ?', [key]);
  }
}