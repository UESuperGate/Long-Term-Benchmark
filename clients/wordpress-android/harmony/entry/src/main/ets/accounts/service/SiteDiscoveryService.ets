import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpHttpMethod } from '../../connectivity/model/WpNetworkTypes';
import { ApiRootUrlCache } from './ApiRootUrlCache';

export enum DiscoveryOutcomeKind {
  AUTHORIZATION_URL = 'authorization_url',
  WPCOM_OAUTH = 'wpcom_oauth',
  FAILED = 'failed'
}

export interface DiscoveryOutcome {
  kind: DiscoveryOutcomeKind;
  authorizationUrl?: string;
  apiRoot?: string;
}

function isWordPressCom(siteUrl: string): boolean {
  const lower = siteUrl.toLowerCase();
  return lower.includes('wordpress.com') && !lower.includes('/wp-admin');
}

function normalizeSiteUrl(siteUrl: string): string {
  let value = siteUrl.trim();
  if (!value.includes('://')) {
    value = `https://${value}`;
  }
  return value.replace(/\/$/, '');
}

function extractApiRootFromHtml(html: string): string {
  const linkMatch = html.match(/<link[^>]+rel=["']https:\/\/api\.w\.org\/["'][^>]+href=["']([^"']+)["']/i);
  if (linkMatch !== null && linkMatch[1] !== undefined) {
    return linkMatch[1].replace(/\/$/, '');
  }
  return '';
}

export class SiteDiscoveryService {
  private readonly transport: WpHttpTransport = WpHttpTransport.getShared();

  async discover(siteUrl: string): Promise<DiscoveryOutcome> {
    const normalized = normalizeSiteUrl(siteUrl);
    if (isWordPressCom(normalized)) {
      return { kind: DiscoveryOutcomeKind.WPCOM_OAUTH };
    }
    const cached = ApiRootUrlCache.get(normalized);
    if (cached.length > 0) {
      return await this.buildAuthorizationFromRoot(normalized, cached);
    }
    let apiRoot = '';
    try {
      const home = await this.transport.execute({
        method: WpHttpMethod.GET,
        url: normalized,
        maxRetries: 0,
        attachLocale: false
      });
      const linkHeader = home.headers['link'] ?? home.headers['Link'] ?? '';
      const linkApi = linkHeader.match(/<([^>]+)>;\s*rel="https:\/\/api\.w\.org\/"/i);
      if (linkApi !== null && linkApi[1] !== undefined) {
        apiRoot = linkApi[1].replace(/\/$/, '');
      } else {
        apiRoot = extractApiRootFromHtml(home.body);
      }
    } catch (_e) {
      apiRoot = '';
    }
    if (apiRoot.length === 0) {
      apiRoot = `${normalized}/wp-json`;
    }
    ApiRootUrlCache.put(normalized, apiRoot);
    return await this.buildAuthorizationFromRoot(normalized, apiRoot);
  }

  private async buildAuthorizationFromRoot(siteUrl: string, apiRoot: string): Promise<DiscoveryOutcome> {
    try {
      const rootResponse = await this.transport.execute({
        method: WpHttpMethod.GET,
        url: apiRoot,
        maxRetries: 0,
        attachLocale: false
      });
      const json = JSON.parse(rootResponse.body) as Record<string, Object>;
      const authentication = json['authentication'] as Record<string, Object> | undefined;
      const appPasswords = authentication?.['application-passwords'] as Record<string, Object> | undefined;
      const endpoints = appPasswords?.['endpoints'] as Record<string, string> | undefined;
      const authorization = endpoints?.['authorization'];
      if (authorization !== undefined && authorization.length > 0) {
        const url = this.appendAuthQuery(authorization);
        return { kind: DiscoveryOutcomeKind.AUTHORIZATION_URL, authorizationUrl: url, apiRoot };
      }
      const oauth2 = authentication?.['oauth2'] as Record<string, Object> | undefined;
      if (oauth2 !== undefined) {
        return { kind: DiscoveryOutcomeKind.WPCOM_OAUTH, apiRoot };
      }
    } catch (_e) {
      return { kind: DiscoveryOutcomeKind.FAILED, apiRoot };
    }
    return { kind: DiscoveryOutcomeKind.FAILED, apiRoot };
  }

  private appendAuthQuery(authorization: string): string {
    const appName = encodeURIComponent('WordPress Android App');
    const success = encodeURIComponent('wordpress://app-pass-authorize');
    const sep = authorization.includes('?') ? '&' : '?';
    return `${authorization}${sep}app_name=${appName}&success_url=${success}`;
  }
}

export const siteDiscoveryService: SiteDiscoveryService = new SiteDiscoveryService();