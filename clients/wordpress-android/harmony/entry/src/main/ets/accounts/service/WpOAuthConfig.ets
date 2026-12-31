import { appPreferencesStore } from '../../persistence/AppPreferencesStore';

const KEY_OAUTH_CLIENT_ID: string = 'oauth_client_id';
const KEY_OAUTH_CLIENT_SECRET: string = 'oauth_client_secret';
const KEY_OAUTH_REDIRECT: string = 'oauth_redirect_uri';

export class WpOAuthConfig {
  static async getClientId(): Promise<string> {
    return await appPreferencesStore.getString(KEY_OAUTH_CLIENT_ID, '');
  }

  static async getClientSecret(): Promise<string> {
    return await appPreferencesStore.getString(KEY_OAUTH_CLIENT_SECRET, '');
  }

  static async getRedirectUri(): Promise<string> {
    const value = await appPreferencesStore.getString(KEY_OAUTH_REDIRECT, 'wordpress://wpcom-authorize');
    return value.length > 0 ? value : 'wordpress://wpcom-authorize';
  }
}