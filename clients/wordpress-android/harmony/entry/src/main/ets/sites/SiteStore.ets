import { AccountSessionStore } from '../persistence/AccountSessionStore';
import { SiteRecord } from '../persistence/model/SiteRecord';
import { wordPressRdbStore } from '../persistence/WordPressRdbStore';
export class SiteStore {
  static async getSites(): Promise<SiteRecord[]> {
    return await wordPressRdbStore.listSites();
  }

  static async getSiteByLocalId(localId: number): Promise<SiteRecord | undefined> {
    return await wordPressRdbStore.getSiteByLocalId(localId);
  }

  static async getSiteBySiteId(siteId: number): Promise<SiteRecord | undefined> {
    return await wordPressRdbStore.getSiteBySiteId(siteId);
  }

  /** FluxCUtils.isSignedInWPComOrHasWPOrgSite */
  static async isSignedInWPComOrHasWPOrgSite(): Promise<boolean> {
    if (AccountSessionStore.isSignedIn()) {
      return true;
    }
    const sites = await SiteStore.getSites();
    return sites.some((site: SiteRecord) => {
      return !site.isWpCom && site.apiRestUsername.length > 0;
    });
  }

  static siteDomain(url: string): string {
    try {
      const normalized = url.includes('://') ? url : `https://${url}`;
      const host = normalized.split('/')[2] ?? url;
      return host;
    } catch (_e) {
      return url;
    }
  }

}