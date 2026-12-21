import relationalStore from '@ohos.data.relationalStore';
import common from '@ohos.app.ability.common';

export class TelegramRdbDatabase {
  private store: relationalStore.RdbStore | null = null;
  readonly dbName: string = 'telegram_messages_v1.db';

  async init(ctx: common.UIAbilityContext): Promise<boolean> {
    try {
      const cfg: relationalStore.StoreConfig = {
        name: this.dbName,
        securityLevel: relationalStore.SecurityLevel.S1,
      };
      this.store = await relationalStore.getRdbStore(ctx, cfg);
      await this.store.executeSql(
        'CREATE TABLE IF NOT EXISTS kv_state (k TEXT PRIMARY KEY, v TEXT NOT NULL)'
      );
      await this.store.executeSql(
        'CREATE TABLE IF NOT EXISTS forum_topics (topic_id INTEGER PRIMARY KEY, title TEXT, unread_count INTEGER)'
      );
      return true;
    } catch (_err) {
      return false;
    }
  }

  isReady(): boolean {
    return this.store !== null;
  }
}
