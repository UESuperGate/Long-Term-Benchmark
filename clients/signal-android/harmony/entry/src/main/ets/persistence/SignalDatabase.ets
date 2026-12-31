import { relationalStore } from '@kit.ArkData';
import type { Context } from '@kit.AbilityKit';
import {
  AttachmentTable,
  CallTable,
  GroupTable,
  InAppPaymentTable,
  MediaTable,
  MessageTable,
  StoryTable,
  RecipientTable,
  SIGNAL_DATABASE_NAME,
  SIGNAL_SCHEMA_VERSION,
  StickerPackTable,
  ThreadTable,
} from './SignalDatabaseTables';

const METADATA_TABLE =
  'CREATE TABLE IF NOT EXISTS signal_metadata (key TEXT PRIMARY KEY, value TEXT)';

export class SignalDatabase {
  private static instance: SignalDatabase | undefined;

  readonly threads: ThreadTable;
  readonly calls: CallTable;
  readonly messages: MessageTable;
  readonly attachments: AttachmentTable;
  readonly recipients: RecipientTable;
  readonly inAppPayments: InAppPaymentTable;
  readonly media: MediaTable;
  readonly groups: GroupTable;
  readonly stories: StoryTable;
  readonly stickerPacks: StickerPackTable;

  private   readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
    this.threads = new ThreadTable(store);
    this.calls = new CallTable(store);
    this.messages = new MessageTable(store);
    this.attachments = new AttachmentTable(store);
    this.recipients = new RecipientTable(store);
    this.inAppPayments = new InAppPaymentTable(store);
    this.media = new MediaTable(store);
    this.groups = new GroupTable(store);
    this.stories = new StoryTable(store);
    this.stickerPacks = new StickerPackTable(store);
  }

  static async init(context: Context): Promise<SignalDatabase> {
    if (SignalDatabase.instance !== undefined) {
      return SignalDatabase.instance;
    }
    const config: relationalStore.StoreConfig = {
      name: SIGNAL_DATABASE_NAME,
      securityLevel: relationalStore.SecurityLevel.S1,
    };
    const store = await relationalStore.getRdbStore(context, config);
    await store.executeSql(METADATA_TABLE);
    await store.executeSql(
      'INSERT OR IGNORE INTO signal_metadata (key, value) VALUES (?, ?)',
      ['schema_version', `${SIGNAL_SCHEMA_VERSION}`]);
    SignalDatabase.instance = new SignalDatabase(store);
    return SignalDatabase.instance;
  }

  static get(): SignalDatabase {
    if (SignalDatabase.instance === undefined) {
      throw new Error('SignalDatabase.init must be called before use');
    }
    return SignalDatabase.instance;
  }

  getSchemaVersion(): number {
    return SIGNAL_SCHEMA_VERSION;
  }
}