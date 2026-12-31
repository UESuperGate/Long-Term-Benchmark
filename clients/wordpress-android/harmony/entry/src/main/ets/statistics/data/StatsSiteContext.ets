import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { siteListStore } from '../../persistence/SiteListStore';

export interface ResolvedStatsSite {
  siteId: number;
  siteUrl: string;
}

export async function resolveStatsSite(): Promise<ResolvedStatsSite | undefined> {
  await AccountSessionStore.hydrate();
  if (!AccountSessionStore.isSignedIn()) {
    return undefined;
  }
  const sites = await siteListStore.listSites();
  const selectedId = await AccountSessionStore.getSelectedSiteLocalId();
  const site = sites.find((s) => s.localId === selectedId) ?? sites[0];
  if (site === undefined || site.siteId <= 0) {
    return undefined;
  }
  return { siteId: site.siteId, siteUrl: site.url };
}

export function isHttpSuccess(statusCode: number): boolean {
  return statusCode >= 200 && statusCode < 300;
}

export function isAuthHttp(statusCode: number): boolean {
  return statusCode === 401 || statusCode === 403;
}