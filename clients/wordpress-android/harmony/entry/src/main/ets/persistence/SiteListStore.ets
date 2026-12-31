import { appPreferencesStore } from './AppPreferencesStore';

export interface LocalSiteEntry {
  localId: number;
  siteId: number;
  name: string;
  url: string;
  isWpComAtomic?: boolean;
}

const SITES_JSON_KEY: string = 'site_list_json';

export class SiteListStore {
  async listSites(): Promise<LocalSiteEntry[]> {
    const raw = await appPreferencesStore.getString(SITES_JSON_KEY, '[]');
    try {
      const parsed = JSON.parse(raw) as LocalSiteEntry[];
      return Array.isArray(parsed) ? parsed : [];
    } catch (_e) {
      return [];
    }
  }

  async saveSites(sites: LocalSiteEntry[]): Promise<void> {
    await appPreferencesStore.setString(SITES_JSON_KEY, JSON.stringify(sites));
  }

  findBySiteId(sites: LocalSiteEntry[], siteId: number): LocalSiteEntry | undefined {
    for (let i = 0; i < sites.length; i++) {
      if (sites[i].siteId === siteId) {
        return sites[i];
      }
    }
    return undefined;
  }
}

export const siteListStore: SiteListStore = new SiteListStore();