import { SiteRecord } from '../persistence/model/SiteRecord';
import { WpApiClientKind, WpApiRootResolver } from './WpApiRootResolver';
import { WpComAuthProvider } from './WpComAuthProvider';
import { WpAuthenticationKind, WpRequestAuth } from './model/WpNetworkTypes';

export interface ResolvedWpApiClient {
  kind: WpApiClientKind;
  apiRootUrl: string;
  resolveAuth: () => WpRequestAuth;
}

/**
 * In-memory client registry mirroring WpApiClientProvider cache invalidation hooks.
 */
export class WpApiClientRegistry {
  private wpComBySiteId: Map<number, ResolvedWpApiClient> = new Map();
  private selfHostedByLocalId: Map<number, ResolvedWpApiClient> = new Map();

  clearAll(): void {
    this.wpComBySiteId.clear();
    this.selfHostedByLocalId.clear();
  }

  clearSelfHostedClient(localSiteId: number): void {
    this.selfHostedByLocalId.delete(localSiteId);
  }

  getClient(site: SiteRecord): ResolvedWpApiClient {
    const kind = WpApiRootResolver.resolveClientKind(site);
    if (kind === WpApiClientKind.WPCOM_REST) {
      const cached = this.wpComBySiteId.get(site.siteId);
      if (cached !== undefined) {
        return cached;
      }
      const client: ResolvedWpApiClient = {
        kind,
        apiRootUrl: WpApiRootResolver.resolveApiRootUrl(site),
        resolveAuth: () => WpComAuthProvider.resolveAuth()
      };
      this.wpComBySiteId.set(site.siteId, client);
      return client;
    }

    const cachedSelf = this.selfHostedByLocalId.get(site.localId);
    if (cachedSelf !== undefined) {
      return cachedSelf;
    }
    const selfHosted: ResolvedWpApiClient = {
      kind,
      apiRootUrl: WpApiRootResolver.resolveApiRootUrl(site),
      resolveAuth: () => ({
        kind: WpAuthenticationKind.BASIC,
        basic: {
          username: site.apiRestUsername,
          password: site.apiRestPassword
        }
      })
    };
    this.selfHostedByLocalId.set(site.localId, selfHosted);
    return selfHosted;
  }
}

export const wpApiClientRegistry: WpApiClientRegistry = new WpApiClientRegistry();