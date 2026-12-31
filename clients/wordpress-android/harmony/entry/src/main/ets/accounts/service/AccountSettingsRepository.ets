import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { accountLocalStore, AccountRecord } from '../../persistence/AccountLocalStore';
import {
  AccountSettingsJson,
  isReauthorizationRequired,
  mapSettingsToAccount,
  parseApiError
} from './AccountJsonMapper';
import { WpConnectivityHelper } from './WpConnectivityHelper';
import { WpNetworkError } from '../../connectivity/model/WpNetworkTypes';

export enum AccountSettingsErrorKind {
  NONE = 'none',
  NO_TOKEN = 'no_token',
  NETWORK = 'network',
  REAUTH = 'reauth',
  SERVER = 'server'
}

export interface AccountSettingsResult {
  ok: boolean;
  account?: AccountRecord;
  errorKind: AccountSettingsErrorKind;
  errorMessage: string;
}

export interface AccountSettingsUpdatePayload {
  user_email?: string;
  user_URL?: string;
  password?: string;
  primary_site_ID?: string;
}

export class AccountSettingsRepository {
  async loadLocal(): Promise<AccountRecord> {
    return await accountLocalStore.load();
  }

  async refreshFromServer(): Promise<AccountSettingsResult> {
    if (!AccountSessionStore.isSignedIn()) {
      return { ok: false, errorKind: AccountSettingsErrorKind.NO_TOKEN, errorMessage: 'fetch_failed' };
    }
    if (!WpConnectivityHelper.hasDefaultNetwork()) {
      const local = await accountLocalStore.load();
      return { ok: true, account: local, errorKind: AccountSettingsErrorKind.NONE, errorMessage: '' };
    }
    try {
      const response = await wpComRestClient.getV1('me/settings/');
      if (response.statusCode < 200 || response.statusCode >= 300) {
        const kind = isReauthorizationRequired(response.body, response.statusCode)
          ? AccountSettingsErrorKind.REAUTH : AccountSettingsErrorKind.SERVER;
        return {
          ok: false,
          errorKind: kind,
          errorMessage: parseApiError(response.body) || 'fetch_failed'
        };
      }
      const json = JSON.parse(response.body) as AccountSettingsJson;
      const local = await accountLocalStore.load();
      const merged = mapSettingsToAccount(local, json);
      await accountLocalStore.save(merged);
      if (merged.userName.length > 0) {
        await AccountSessionStore.setAccountUserName(merged.userName);
      }
      return { ok: true, account: merged, errorKind: AccountSettingsErrorKind.NONE, errorMessage: '' };
    } catch (error) {
      const message = error instanceof WpNetworkError ? error.message : String(error);
      return { ok: false, errorKind: AccountSettingsErrorKind.NETWORK, errorMessage: message };
    }
  }

  async updateSetting(payload: AccountSettingsUpdatePayload): Promise<AccountSettingsResult> {
    if (!AccountSessionStore.isSignedIn()) {
      return { ok: false, errorKind: AccountSettingsErrorKind.NO_TOKEN, errorMessage: 'save_failed' };
    }
    if (!WpConnectivityHelper.hasDefaultNetwork()) {
      return { ok: false, errorKind: AccountSettingsErrorKind.NETWORK, errorMessage: 'no_network' };
    }
    try {
      const response = await wpComRestClient.postV1('me/settings/', payload);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        const kind = isReauthorizationRequired(response.body, response.statusCode)
          ? AccountSettingsErrorKind.REAUTH : AccountSettingsErrorKind.SERVER;
        return {
          ok: false,
          errorKind: kind,
          errorMessage: parseApiError(response.body) || 'save_failed'
        };
      }
      const json = JSON.parse(response.body) as AccountSettingsJson;
      const local = await accountLocalStore.load();
      const merged = mapSettingsToAccount(local, json);
      await accountLocalStore.save(merged);
      return { ok: true, account: merged, errorKind: AccountSettingsErrorKind.NONE, errorMessage: '' };
    } catch (error) {
      const message = error instanceof WpNetworkError ? error.message : String(error);
      return { ok: false, errorKind: AccountSettingsErrorKind.NETWORK, errorMessage: message };
    }
  }

  async closeAccount(): Promise<AccountSettingsResult> {
    if (!AccountSessionStore.isSignedIn()) {
      return { ok: false, errorKind: AccountSettingsErrorKind.NO_TOKEN, errorMessage: 'close_failed' };
    }
    try {
      const response = await wpComRestClient.postV1('me/account/close');
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return {
          ok: false,
          errorKind: AccountSettingsErrorKind.SERVER,
          errorMessage: parseApiError(response.body) || 'close_failed'
        };
      }
      await AccountSessionStore.clearAccessToken();
      await accountLocalStore.clear();
      return { ok: true, errorKind: AccountSettingsErrorKind.NONE, errorMessage: '' };
    } catch (error) {
      const message = error instanceof WpNetworkError ? error.message : String(error);
      return { ok: false, errorKind: AccountSettingsErrorKind.NETWORK, errorMessage: message };
    }
  }
}

export const accountSettingsRepository: AccountSettingsRepository = new AccountSettingsRepository();