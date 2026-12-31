import { wpComV11RestClient } from '../../connectivity/WpComV11RestClient';
import { WpHttpMethod, WpHttpRequestOptions } from '../../connectivity/model/WpNetworkTypes';
import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpComAuthProvider } from '../../connectivity/WpComAuthProvider';
import { WpApiRootResolver } from '../../connectivity/WpApiRootResolver';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { SiteRecord } from '../../persistence/model/SiteRecord';

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

export interface RegisterSiteInput {
  url: string;
  localId?: number;
  siteId?: number;
  name?: string;
  isWpCom?: boolean;
  isUsingWpComRestApi?: boolean;
  wpApiRestUrl?: string;
  apiRestUsername?: string;
  apiRestPassword?: string;
  isJetpackInstalled?: boolean;
  isJetpackConnected?: boolean;
  username?: string;
  password?: string;
  loginUrl?: string;
  hasStatsModule?: boolean;
}

export interface JetpackSiteSnapshot extends SiteRecord {
  isJetpackInstalled: boolean;
  isJetpackConnected: boolean;
  username: string;
  password: string;
  loginUrl: string;
  hasStatsModule: boolean;
}

const sitesByUrl: Map<string, JetpackSiteSnapshot> = new Map();
let selectedSiteUrl: string = '';

export class SiteRepository {
  static registerSite(snapshot: RegisterSiteInput): JetpackSiteSnapshot {
    const existing = sitesByUrl.get(snapshot.url);
    const merged: JetpackSiteSnapshot = {
      localId: snapshot.localId ?? existing?.localId ?? sitesByUrl.size + 1,
      siteId: snapshot.siteId ?? existing?.siteId ?? 0,
      name: snapshot.name ?? existing?.name ?? snapshot.url,
      url: snapshot.url,
      isWpCom: snapshot.isWpCom ?? existing?.isWpCom ?? false,
      isUsingWpComRestApi: snapshot.isUsingWpComRestApi ?? existing?.isUsingWpComRestApi ?? false,
      wpApiRestUrl: snapshot.wpApiRestUrl ?? existing?.wpApiRestUrl,
      apiRestUsername: snapshot.apiRestUsername ?? existing?.apiRestUsername ?? '',
      apiRestPassword: snapshot.apiRestPassword ?? existing?.apiRestPassword ?? '',
      isJetpackInstalled: snapshot.isJetpackInstalled ?? existing?.isJetpackInstalled ?? false,
      isJetpackConnected: snapshot.isJetpackConnected ?? existing?.isJetpackConnected ?? false,
      username: snapshot.username ?? existing?.username ?? snapshot.apiRestUsername ?? '',
      password: snapshot.password ?? existing?.password ?? snapshot.apiRestPassword ?? '',
      loginUrl: snapshot.loginUrl ?? existing?.loginUrl ?? SiteRepository.defaultLoginUrl(snapshot.url),
      hasStatsModule: snapshot.hasStatsModule ?? existing?.hasStatsModule ?? false
    };
    sitesByUrl.set(merged.url, merged);
    if (selectedSiteUrl.length === 0) {
      selectedSiteUrl = merged.url;
    }
    return merged;
  }

  static setSelectedSiteUrl(url: string): void {
    selectedSiteUrl = url;
  }

  static getSelectedSite(): JetpackSiteSnapshot | undefined {
    if (selectedSiteUrl.length > 0) {
      return sitesByUrl.get(selectedSiteUrl);
    }
    const values = Array.from(sitesByUrl.values());
    return values.length > 0 ? values[0] : undefined;
  }

  static getByUrl(url: string): JetpackSiteSnapshot | undefined {
    return sitesByUrl.get(url);
  }

  static getByLocalId(localId: number): JetpackSiteSnapshot | undefined {
    for (const site of sitesByUrl.values()) {
      if (site.localId === localId) return site;
    }
    return undefined;
  }

  static defaultLoginUrl(siteUrl: string): string {
    const base = siteUrl.endsWith('/') ? siteUrl.substring(0, siteUrl.length - 1) : siteUrl;
    return `${base}/wp-login.php`;
  }

  static async fetchSitesList(): Promise<void> {
    if (!AccountSessionStore.isSignedIn()) {
      return;
    }
    const sitesQuery = stringQuery();
    sitesQuery.fields = 'ID,URL,name,options';
    const response = await wpComV11RestClient.getV11('me/sites/', sitesQuery);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return;
    }
    try {
      const list = JSON.parse(response.body) as Object[];
      for (let i = 0; i < list.length; i++) {
        const row = list[i] as Record<string, Object>;
        const url = String(row['URL'] ?? '');
        if (url.length === 0) continue;
        const options = row['options'] as Record<string, Object> | undefined;
        const jetpack = options?.['jetpack'] === true;
        const connected = options?.['is_automated_transfer'] === true || jetpack;
        const registerInput: RegisterSiteInput = {
          url,
          siteId: Number(row['ID'] ?? 0),
          name: String(row['name'] ?? url),
          isWpCom: true,
          isUsingWpComRestApi: true,
          isJetpackInstalled: jetpack,
          isJetpackConnected: connected,
          hasStatsModule: jetpack
        };
        SiteRepository.registerSite(registerInput);
      }
    } catch (_) {
      // keep cached sites
    }
  }

  static async refreshSite(site: JetpackSiteSnapshot): Promise<JetpackSiteSnapshot> {
    if (site.siteId > 0 && AccountSessionStore.isSignedIn()) {
      const response = await wpComV11RestClient.getV11(`sites/${site.siteId}`);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        try {
          const row = JSON.parse(response.body) as Record<string, Object>;
          const options = row['options'] as Record<string, Object> | undefined;
          const jetpack = options?.['jetpack'] === true;
          site.isJetpackInstalled = jetpack;
          site.isJetpackConnected = jetpack || site.isJetpackConnected;
          site.hasStatsModule = jetpack;
          sitesByUrl.set(site.url, site);
        } catch (_) {
        }
      }
      return site;
    }
    const transport = WpHttpTransport.getShared();
    const apiRoot = WpApiRootResolver.resolveApiRootUrl(site);
    try {
      const connectionReq: WpHttpRequestOptions = {
        method: WpHttpMethod.GET,
        url: `${apiRoot}/jetpack/v4/connection`,
        auth: WpComAuthProvider.resolveSelfHostedBasicAuth(site.apiRestUsername, site.apiRestPassword)
      };
      const response = await transport.execute(connectionReq);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        const payload = JSON.parse(response.body) as Record<string, Object>;
        const active = payload['isActive'] === true;
        site.isJetpackConnected = active;
        site.isJetpackInstalled = active || site.isJetpackInstalled;
        sitesByUrl.set(site.url, site);
      }
    } catch (_) {
    }
    return site;
  }
}

/** Route param bag for passing a site across Jetpack pages. */
export interface SiteRouteParams {
  siteUrl?: string;
  siteId?: number;
  localId?: number;
  username?: string;
  password?: string;
  loginUrl?: string;
  isJetpackInstalled?: boolean;
  isJetpackConnected?: boolean;
}

export function resolveSiteFromParams(params?: SiteRouteParams): JetpackSiteSnapshot | undefined {
  if (params === undefined) {
    return SiteRepository.getSelectedSite();
  }
  if (params.siteUrl !== undefined && params.siteUrl.length > 0) {
    const found = SiteRepository.getByUrl(params.siteUrl);
    if (found !== undefined) return found;
    const fromParams: RegisterSiteInput = {
      url: params.siteUrl,
      siteId: params.siteId ?? 0,
      localId: params.localId,
      username: params.username,
      password: params.password,
      loginUrl: params.loginUrl,
      isJetpackInstalled: params.isJetpackInstalled,
      isJetpackConnected: params.isJetpackConnected,
      apiRestUsername: params.username ?? '',
      apiRestPassword: params.password ?? ''
    };
    return SiteRepository.registerSite(fromParams);
  }
  return SiteRepository.getSelectedSite();
}