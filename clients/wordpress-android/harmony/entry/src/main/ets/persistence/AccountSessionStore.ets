import { appPreferencesStore } from './AppPreferencesStore';

const KEY_ACCESS_TOKEN: string = 'access_token';
const KEY_ACCOUNT_USER_NAME: string = 'account_user_name';
const KEY_SELECTED_SITE_LOCAL_ID: string = 'selected_site_local_id';

/**
 * In-process session mirror of AccountStore access token used by WpComAuthProvider.
 */
export class AccountSessionStore {
  private static cachedToken: string = '';
  private static tokenLoaded: boolean = false;

  static async hydrate(): Promise<void> {
    AccountSessionStore.cachedToken = await appPreferencesStore.getString(KEY_ACCESS_TOKEN, '');
    AccountSessionStore.tokenLoaded = true;
  }

  static getAccessToken(): string {
    return AccountSessionStore.cachedToken;
  }

  static async setAccessToken(token: string): Promise<void> {
    AccountSessionStore.cachedToken = token;
    AccountSessionStore.tokenLoaded = true;
    await appPreferencesStore.setString(KEY_ACCESS_TOKEN, token);
  }

  static async clearAccessToken(): Promise<void> {
    AccountSessionStore.cachedToken = '';
    await appPreferencesStore.setString(KEY_ACCESS_TOKEN, '');
  }

  static isSignedIn(): boolean {
    return AccountSessionStore.cachedToken.length > 0;
  }

  static async getAccountUserName(): Promise<string> {
    return await appPreferencesStore.getString(KEY_ACCOUNT_USER_NAME, '');
  }

  static async setAccountUserName(userName: string): Promise<void> {
    await appPreferencesStore.setString(KEY_ACCOUNT_USER_NAME, userName);
  }

  static async getSelectedSiteLocalId(): Promise<number> {
    return await appPreferencesStore.getNumber(KEY_SELECTED_SITE_LOCAL_ID, -1);
  }

  static async setSelectedSiteLocalId(localId: number): Promise<void> {
    await appPreferencesStore.setNumber(KEY_SELECTED_SITE_LOCAL_ID, localId);
  }
}