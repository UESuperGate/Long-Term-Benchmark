import { appPreferencesStore } from '../persistence/AppPreferencesStore';
import { SiteRecord } from '../persistence/model/SiteRecord';

const PREF_SELECTED_SITE_JSON: string = 'selected_site_json';

export class SelectedSiteStore {
  private cached?: SiteRecord;

  async setSelectedSite(site: SiteRecord): Promise<void> {
    this.cached = site;
    await appPreferencesStore.setString(PREF_SELECTED_SITE_JSON, JSON.stringify(site));
  }

  async getSelectedSite(): Promise<SiteRecord | null> {
    if (this.cached !== undefined) {
      return this.cached;
    }
    const raw = await appPreferencesStore.getString(PREF_SELECTED_SITE_JSON, '');
    if (raw.length === 0) {
      return null;
    }
    try {
      const parsed = JSON.parse(raw) as SiteRecord;
      this.cached = parsed;
      return parsed;
    } catch (_e) {
      return null;
    }
  }
}

export const selectedSiteStore: SelectedSiteStore = new SelectedSiteStore();