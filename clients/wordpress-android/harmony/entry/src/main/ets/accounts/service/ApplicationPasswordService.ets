import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpAuthenticationKind, WpHttpMethod } from '../../connectivity/model/WpNetworkTypes';
import { siteCredentialsStore, SiteCredentialRecord } from './SiteCredentialsStore';
import { DiscoveryOutcomeKind, siteDiscoveryService } from './SiteDiscoveryService';
import { deviceInfo } from '@kit.BasicServicesKit';

export interface AppPasswordCreateResult {
  ok: boolean;
  password?: string;
  manualAuthorizationUrl?: string;
  error?: string;
  wpComOAuth?: boolean;
}

function randomUuid(): string {
  const template = 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx';
  return template.replace(/[xy]/g, (c) => {
    const r = Math.floor(Math.random() * 16);
    const v = c === 'x' ? r : (r & 0x3) | 0x8;
    return v.toString(16);
  });
}

function buildAppPasswordName(): string {
  let deviceName = 'HarmonyOS';
  try {
    deviceName = deviceInfo.marketName || deviceInfo.productModel || deviceName;
  } catch (_e) {
    // use default
  }
  const now = new Date();
  const stamp = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate())
    .padStart(2, '0')}_${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
  return `WordPress Android App on ${deviceName}-${stamp}`;
}

export class ApplicationPasswordService {
  private readonly transport: WpHttpTransport = WpHttpTransport.getShared();

  async createForSite(record: SiteCredentialRecord): Promise<AppPasswordCreateResult> {
    if (record.username.length === 0 || record.loginPassword.length === 0) {
      return await this.fallbackManual(record.siteUrl);
    }
    const apiRoot = record.apiRoot.length > 0 ? record.apiRoot : `${record.siteUrl.replace(/\/$/, '')}/wp-json`;
    const appId = randomUuid();
    const name = buildAppPasswordName();
    const endpoint = `${apiRoot.replace(/\/$/, '')}/wp/v2/users/me/application-passwords`;
    try {
      const response = await this.transport.execute({
        method: WpHttpMethod.POST,
        url: endpoint,
        body: JSON.stringify({ app_id: appId, name }),
        auth: {
          kind: WpAuthenticationKind.BASIC,
          basic: { username: record.username, password: record.loginPassword }
        },
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json'
        },
        maxRetries: 0,
        attachLocale: false
      });
      if (response.statusCode >= 200 && response.statusCode < 300) {
        const json = JSON.parse(response.body) as Record<string, string>;
        const password = json['password'];
        if (password !== undefined && password.length > 0) {
          const updated: SiteCredentialRecord = {
            localSiteId: record.localSiteId,
            siteUrl: record.siteUrl,
            apiRoot: apiRoot,
            username: record.username,
            loginPassword: record.loginPassword,
            applicationPassword: password
          };
          await siteCredentialsStore.upsert(updated);
          return { ok: true, password };
        }
      }
    } catch (_e) {
      // fall through to manual discovery
    }
    return await this.fallbackManual(record.siteUrl);
  }

  private async fallbackManual(siteUrl: string): Promise<AppPasswordCreateResult> {
    const discovery = await siteDiscoveryService.discover(siteUrl);
    if (discovery.kind === DiscoveryOutcomeKind.AUTHORIZATION_URL && discovery.authorizationUrl !== undefined) {
      return { ok: false, manualAuthorizationUrl: discovery.authorizationUrl };
    }
    if (discovery.kind === DiscoveryOutcomeKind.WPCOM_OAUTH) {
      return { ok: false, wpComOAuth: true, error: 'wpcom_oauth' };
    }
    return { ok: false, error: 'generic_error' };
  }
}

export const applicationPasswordService: ApplicationPasswordService = new ApplicationPasswordService();