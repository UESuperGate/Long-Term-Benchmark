import type { Context } from '@kit.AbilityKit';
import { KeyValueDatabase } from '../persistence/KeyValueDatabase';
import { KeyValueStore } from './KeyValueStore';
import {
  AccountValues,
  BackupValues,
  EmojiValues,
  InternalValues,
  InAppPaymentsValues,
  LabsValues,
  MiscellaneousValues,
  NotificationProfileValues,
  PaymentsValues,
  ProxyValues,
  RateLimitValues,
  RegistrationValues,
  SettingsValues,
  StorageServiceValues,
  SvrValues,
  UiHintValues,
} from './SignalStoreNamespaces';

export class SignalStore {
  private static instance: SignalStore | undefined;

  readonly account: AccountValues;
  readonly backup: BackupValues;
  readonly registration: RegistrationValues;
  readonly svr: SvrValues;
  readonly misc: MiscellaneousValues;
  readonly settings: SettingsValues;
  readonly labs: LabsValues;
  readonly proxy: ProxyValues;
  readonly uiHints: UiHintValues;
  readonly rateLimit: RateLimitValues;
  readonly emoji: EmojiValues;
  readonly payments: PaymentsValues;
  readonly storageService: StorageServiceValues;
  readonly notificationProfile: NotificationProfileValues;
  readonly internal: InternalValues;
  readonly inAppPayments: InAppPaymentsValues;

  private   readonly keyValueStore: KeyValueStore;

  constructor(keyValueStore: KeyValueStore) {
    this.keyValueStore = keyValueStore;
    this.account = new AccountValues(keyValueStore);
    this.backup = new BackupValues(keyValueStore);
    this.registration = new RegistrationValues(keyValueStore);
    this.svr = new SvrValues(keyValueStore);
    this.misc = new MiscellaneousValues(keyValueStore);
    this.settings = new SettingsValues(keyValueStore);
    this.labs = new LabsValues(keyValueStore);
    this.proxy = new ProxyValues(keyValueStore);
    this.uiHints = new UiHintValues(keyValueStore);
    this.rateLimit = new RateLimitValues(keyValueStore);
    this.emoji = new EmojiValues(keyValueStore);
    this.payments = new PaymentsValues(keyValueStore);
    this.storageService = new StorageServiceValues(keyValueStore);
    this.notificationProfile = new NotificationProfileValues(keyValueStore);
    this.internal = new InternalValues(keyValueStore);
    this.inAppPayments = new InAppPaymentsValues(keyValueStore);
  }

  static async init(context: Context): Promise<void> {
    if (SignalStore.instance !== undefined) {
      return;
    }
    const db = await KeyValueDatabase.getInstance(context);
    const store = new KeyValueStore(db);
    await store.ensureReady();
    SignalStore.instance = new SignalStore(store);
  }

  static get(): SignalStore {
    if (SignalStore.instance === undefined) {
      throw new Error('SignalStore.init must be called before use');
    }
    return SignalStore.instance;
  }
}