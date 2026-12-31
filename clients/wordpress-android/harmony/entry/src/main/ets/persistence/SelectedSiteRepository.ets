import { AccountSessionStore } from './AccountSessionStore';
import { SiteRecord } from './model/SiteRecord';

/** In-memory selected site with optional registration from site list flows. */
export class SelectedSiteRepository {
  private static sites: Map<number, SiteRecord> = new Map();

  static registerSite(site: SiteRecord): void {
    SelectedSiteRepository.sites.set(site.localId, site);
  }

  static getSiteByLocalId(localId: number): SiteRecord | undefined {
    return SelectedSiteRepository.sites.get(localId);
  }

  static async getSelectedSite(): Promise<SiteRecord | undefined> {
    const localId = await AccountSessionStore.getSelectedSiteLocalId();
    if (localId < 0) {
      return undefined;
    }
    return SelectedSiteRepository.sites.get(localId);
  }
}