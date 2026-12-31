import { relationalStore } from '@kit.ArkData';
import type { Context } from '@kit.AbilityKit';

export const LOG_DATABASE_NAME = 'signal-logs.db';

export interface LogRow {
  id: number;
  createdAt: number;
  keepLonger: boolean;
  body: string;
}

const CREATE_LOG_TABLE =
  'CREATE TABLE IF NOT EXISTS log (_id INTEGER PRIMARY KEY AUTOINCREMENT, created_at INTEGER, keep_longer INTEGER DEFAULT 0, body TEXT, size INTEGER)';

export class LogDatabase {
  private static instance: LogDatabase | undefined;

  private   readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  static async getInstance(context: Context): Promise<LogDatabase> {
    if (LogDatabase.instance !== undefined) {
      return LogDatabase.instance;
    }
    const config: relationalStore.StoreConfig = {
      name: LOG_DATABASE_NAME,
      securityLevel: relationalStore.SecurityLevel.S1,
    };
    const store = await relationalStore.getRdbStore(context, config);
    await store.executeSql(CREATE_LOG_TABLE);
    LogDatabase.instance = new LogDatabase(store);
    return LogDatabase.instance;
  }

  async append(body: string, keepLonger: boolean = false): Promise<void> {
    const now = Date.now();
    await this.store.executeSql(
      'INSERT INTO log (created_at, keep_longer, body, size) VALUES (?, ?, ?, ?)',
      [now, keepLonger ? 1 : 0, body, body.length],
    );
  }

  async readBefore(timestamp: number): Promise<LogRow[]> {
    const rows: LogRow[] = [];
    try {
      const result = await this.store.querySql(
        'SELECT _id, created_at, keep_longer, body FROM log WHERE created_at < ?',
        [timestamp],
      );
      while (result.goToNextRow()) {
        rows.push({
          id: result.getLong(result.getColumnIndex('_id')),
          createdAt: result.getLong(result.getColumnIndex('created_at')),
          keepLonger: result.getLong(result.getColumnIndex('keep_longer')) === 1,
          body: result.getString(result.getColumnIndex('body')),
        });
      }
      result.close();
    } catch (_err) {
    }
    return rows;
  }

  async trimToBudget(maxBytes: number = 20 * 1024 * 1024): Promise<void> {
    try {
      await this.store.executeSql(
        'DELETE FROM log WHERE keep_longer = 0 AND _id NOT IN (SELECT _id FROM log ORDER BY created_at DESC LIMIT 5000)',
      );
    } catch (_err) {
    }
    console.info(`[LogDatabase] trim target ${maxBytes} bytes`);
  }
}