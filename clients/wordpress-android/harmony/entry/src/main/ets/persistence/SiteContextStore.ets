import { appPreferencesStore } from './AppPreferencesStore';
import { SiteRecord } from './model/SiteRecord';
import { AccountSessionStore } from './AccountSessionStore';

const KEY_SITE_JSON: string = 'active_site_record_json';

/**
 * Minimal selected-site holder until full SiteStore lands.
 * Media flows require site id + REST routing fields from SiteRecord.
 */
export class SiteContextStore {
  private static cached: SiteRecord | undefined;

  static async hydrate(): Promise<void> {
    const json = await appPreferencesStore.getString(KEY_SITE_JSON, '');
    if (json.length === 0) {
      SiteContextStore.cached = undefined;
      return;
    }
    try {
      SiteContextStore.cached = JSON.parse(json) as SiteRecord;
    } catch (_e) {
      SiteContextStore.cached = undefined;
    }
  }

  static async setActiveSite(site: SiteRecord): Promise<void> {
    SiteContextStore.cached = site;
    await appPreferencesStore.setString(KEY_SITE_JSON, JSON.stringify(site));
    await AccountSessionStore.setSelectedSiteLocalId(site.localId);
  }

  static getActiveSite(): SiteRecord | undefined {
    return SiteContextStore.cached;
  }

  static requireActiveSite(): SiteRecord {
    const site = SiteContextStore.cached;
    if (site === undefined) {
      throw new Error('No active site');
    }
    return site;
  }
}