import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WPCOM_OAUTH_AUTHORIZE_URL, WPCOM_OAUTH_TOKEN_URL } from '../../connectivity/WpNetworkConstants';
import { WpHttpMethod } from '../../connectivity/model/WpNetworkTypes';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { accountLocalStore } from '../../persistence/AccountLocalStore';
import { mapSettingsToAccount, AccountSettingsJson } from './AccountJsonMapper';
import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { siteListStore, LocalSiteEntry } from '../../persistence/SiteListStore';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { WpOAuthConfig } from './WpOAuthConfig';

const KEY_PENDING_LOGIN_FLOW: string = 'pending_login_flow';

interface WpComMeJson extends AccountSettingsJson {
  primary_blog?: number;
  primary_site_ID?: number;
  username?: string;
  display_name?: string;
  email?: string;
}

interface WpComSiteRowJson {
  ID?: number;
  id?: number;
  name?: string;
  title?: string;
  URL?: string;
  url?: string;
  is_wpcom_atomic?: boolean;
}

interface WpComSitesListJson {
  sites?: WpComSiteRowJson[];
}

export class WpComLoginService {
  private readonly transport: WpHttpTransport = WpHttpTransport.getShared();

  async buildAuthorizeUrl(): Promise<string> {
    const clientId = await WpOAuthConfig.getClientId();
    const redirect = await WpOAuthConfig.getRedirectUri();
    return `${WPCOM_OAUTH_AUTHORIZE_URL}?client_id=${encodeURIComponent(clientId)}` +
      `&redirect_uri=${encodeURIComponent(redirect)}` +
      '&response_type=code&scope=global';
  }

  async savePendingFlow(flow: string): Promise<void> {
    await appPreferencesStore.setString(KEY_PENDING_LOGIN_FLOW, flow);
  }

  async exchangeCode(code: string): Promise<boolean> {
    const clientId = await WpOAuthConfig.getClientId();
    const clientSecret = await WpOAuthConfig.getClientSecret();
    const redirect = await WpOAuthConfig.getRedirectUri();
    const body = [
      `client_id=${encodeURIComponent(clientId)}`,
      `redirect_uri=${encodeURIComponent(redirect)}`,
      `client_secret=${encodeURIComponent(clientSecret)}`,
      `code=${encodeURIComponent(code)}`,
      'grant_type=authorization_code'
    ].join('&');
    const response = await this.transport.execute({
      method: WpHttpMethod.POST,
      url: WPCOM_OAUTH_TOKEN_URL,
      body,
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      attachLocale: false,
      maxRetries: 0
    });
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return false;
    }
    const json = JSON.parse(response.body) as Record<string, string>;
    const token = json['access_token'];
    if (token === undefined || token.length === 0) {
      return false;
    }
    await AccountSessionStore.setAccessToken(token);
    await this.fetchAccountAndSites();
    return true;
  }

  async fetchAccountAndSites(): Promise<void> {
    const me = await wpComRestClient.getV1('me/');
    if (me.statusCode >= 200 && me.statusCode < 300) {
      const accountJson = JSON.parse(me.body) as WpComMeJson;
      const local = await accountLocalStore.load();
      let merged = mapSettingsToAccount(local, accountJson);
      const primary = Number(accountJson.primary_blog ?? accountJson.primary_site_ID ?? 0);
      merged.primarySiteId = primary;
      merged.userName = String(accountJson.username ?? merged.userName);
      merged.displayName = String(accountJson.display_name ?? merged.displayName);
      merged.email = String(accountJson.email ?? merged.email);
      await accountLocalStore.save(merged);
      await AccountSessionStore.setAccountUserName(merged.userName);
    }
    const sitesResponse = await wpComRestClient.getV1('me/sites');
    if (sitesResponse.statusCode >= 200 && sitesResponse.statusCode < 300) {
      const payload = JSON.parse(sitesResponse.body) as WpComSitesListJson;
      const sites = payload.sites ?? [];
      const mapped: LocalSiteEntry[] = [];
      for (let index = 0; index < sites.length; index++) {
        const row = sites[index];
        mapped.push({
          localId: index + 1,
          siteId: Number(row.ID ?? row.id ?? 0),
          name: String(row.name ?? row.title ?? ''),
          url: String(row.URL ?? row.url ?? ''),
          isWpComAtomic: row.is_wpcom_atomic === true
        });
      }
      await siteListStore.saveSites(mapped);
    }
  }
}

export const wpComLoginService: WpComLoginService = new WpComLoginService();