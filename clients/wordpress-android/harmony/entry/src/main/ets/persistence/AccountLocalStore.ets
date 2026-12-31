import { appPreferencesStore } from './AppPreferencesStore';

/** Default account local id — AccountSqlUtils.java:18 */
export const DEFAULT_ACCOUNT_LOCAL_ID: number = 1;

export interface AccountRecord {
  localId: number;
  userName: string;
  displayName: string;
  email: string;
  newEmail: string;
  pendingEmailChange: boolean;
  primarySiteId: number;
  webAddress: string;
  userLoginCanBeChanged: boolean;
}

const PREFIX: string = 'account_model_';

function key(field: string): string {
  return `${PREFIX}${field}`;
}

const DEFAULT_RECORD: AccountRecord = {
  localId: DEFAULT_ACCOUNT_LOCAL_ID,
  userName: '',
  displayName: '',
  email: '',
  newEmail: '',
  pendingEmailChange: false,
  primarySiteId: 0,
  webAddress: '',
  userLoginCanBeChanged: false
};

export class AccountLocalStore {
  async load(): Promise<AccountRecord> {
    return {
      localId: DEFAULT_ACCOUNT_LOCAL_ID,
      userName: await appPreferencesStore.getString(key('user_name'), ''),
      displayName: await appPreferencesStore.getString(key('display_name'), ''),
      email: await appPreferencesStore.getString(key('email'), ''),
      newEmail: await appPreferencesStore.getString(key('new_email'), ''),
      pendingEmailChange: await appPreferencesStore.getBoolean(key('pending_email_change'), false),
      primarySiteId: await appPreferencesStore.getNumber(key('primary_site_id'), 0),
      webAddress: await appPreferencesStore.getString(key('web_address'), ''),
      userLoginCanBeChanged: await appPreferencesStore.getBoolean(key('user_login_can_be_changed'), false)
    };
  }

  async save(record: AccountRecord): Promise<void> {
    await appPreferencesStore.setString(key('user_name'), record.userName);
    await appPreferencesStore.setString(key('display_name'), record.displayName);
    await appPreferencesStore.setString(key('email'), record.email);
    await appPreferencesStore.setString(key('new_email'), record.newEmail);
    await appPreferencesStore.setBoolean(key('pending_email_change'), record.pendingEmailChange);
    await appPreferencesStore.setNumber(key('primary_site_id'), record.primarySiteId);
    await appPreferencesStore.setString(key('web_address'), record.webAddress);
    await appPreferencesStore.setBoolean(key('user_login_can_be_changed'), record.userLoginCanBeChanged);
  }

  async clear(): Promise<void> {
    await this.save({
      localId: DEFAULT_RECORD.localId,
      userName: DEFAULT_RECORD.userName,
      displayName: DEFAULT_RECORD.displayName,
      email: DEFAULT_RECORD.email,
      newEmail: DEFAULT_RECORD.newEmail,
      pendingEmailChange: DEFAULT_RECORD.pendingEmailChange,
      primarySiteId: DEFAULT_RECORD.primarySiteId,
      webAddress: DEFAULT_RECORD.webAddress,
      userLoginCanBeChanged: DEFAULT_RECORD.userLoginCanBeChanged
    });
  }
}

export const accountLocalStore: AccountLocalStore = new AccountLocalStore();