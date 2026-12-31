import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpAuthenticationKind, WpBasicCredentials, WpHttpMethod, WpRequestAuth } from '../../connectivity/model/WpNetworkTypes';
import { siteCredentialsStore, SiteCredentialRecord } from './SiteCredentialsStore';
import { PasswordItem } from '../model/ApplicationPasswordsListPage2/PasswordItem';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';

export class ApplicationPasswordListRepository {
  private readonly transport: WpHttpTransport = WpHttpTransport.getShared();

  private static resolveAuth(site: SiteCredentialRecord): WpRequestAuth | undefined {
    if (site.applicationPassword.length > 0) {
      const basic: WpBasicCredentials = {
        username: site.username,
        password: site.applicationPassword
      };
      const auth: WpRequestAuth = { kind: WpAuthenticationKind.BASIC, basic: basic };
      return auth;
    }
    if (AccountSessionStore.isSignedIn()) {
      return undefined;
    }
    const basic: WpBasicCredentials = {
      username: site.username,
      password: site.loginPassword
    };
    const auth: WpRequestAuth = { kind: WpAuthenticationKind.BASIC, basic: basic };
    return auth;
  }

  async fetchForSelectedSite(localSiteId: number): Promise<PasswordItem[]> {
    const sites = await siteCredentialsStore.loadAll();
    const site = sites.find((entry) => entry.localSiteId === localSiteId);
    if (site === undefined) {
      return [];
    }
    return await this.fetchForSite(site);
  }

  async fetchForSite(site: SiteCredentialRecord): Promise<PasswordItem[]> {
    const apiRoot = site.apiRoot.length > 0 ? site.apiRoot : `${site.siteUrl.replace(/\/$/, '')}/wp-json`;
    const endpoint = `${apiRoot.replace(/\/$/, '')}/wp/v2/users/me/application-passwords`;
    const auth: WpRequestAuth | undefined = ApplicationPasswordListRepository.resolveAuth(site);
    try {
      const response = await this.transport.execute({
        method: WpHttpMethod.GET,
        url: endpoint,
        auth,
        attachLocale: false,
        maxRetries: 0
      });
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return [];
      }
      const rows = JSON.parse(response.body) as Array<Record<string, string>>;
      const items: PasswordItem[] = [];
      for (const row of rows) {
        const item = new PasswordItem();
        item.uuid = row['uuid'] ?? '';
        item.name = row['name'] ?? '';
        item.created = row['created'] ?? '';
        item.lastUsed = row['last_used'] ?? '';
        item.lastIp = row['last_ip'] ?? '';
        items.push(item);
      }
      return items;
    } catch (_e) {
      return [];
    }
  }
}

export const applicationPasswordListRepository: ApplicationPasswordListRepository =
  new ApplicationPasswordListRepository();