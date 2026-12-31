import { appPreferencesStore } from '../persistence/AppPreferencesStore';
import { PREF_PRIMARY_SITE_ID } from '../persistence/AppPreferenceKeys';
import { AccountSessionStore } from '../persistence/AccountSessionStore';
import { SiteRecord } from '../persistence/model/SiteRecord';
import { SelectedSiteRepository as SiteCredentialRegistry } from '../persistence/SelectedSiteRepository';
import { SelectedSiteStore } from '../persistence/SelectedSiteStore';
import { selectedSiteStore } from './SelectedSiteStore';
import { SiteStore } from './SiteStore';

export const SELECTED_SITE_UNAVAILABLE: number = -1;

/** WPMainActivity.initSelectedSite / SelectedSiteRepository.kt */
export class SelectedSiteRepository {
  private static selected: SiteRecord | undefined = undefined;

  static getSelectedSite(): SiteRecord | undefined {
    return SelectedSiteRepository.selected;
  }

  static hasSelectedSite(): boolean {
    return SelectedSiteRepository.selected !== undefined;
  }

  private static async syncSiteRegistries(site: SiteRecord): Promise<void> {
    SiteCredentialRegistry.registerSite(site);
    await selectedSiteStore.setSelectedSite(site);
    await SelectedSiteStore.setRemoteSiteId(site.siteId);
    await SelectedSiteStore.setLocalSiteId(site.localId);
  }

  static async updateSite(site: SiteRecord): Promise<void> {
    SelectedSiteRepository.selected = site;
    await AccountSessionStore.setSelectedSiteLocalId(site.localId);
    await SelectedSiteRepository.syncSiteRegistries(site);
  }

  static async removeSite(): Promise<void> {
    SelectedSiteRepository.selected = undefined;
    await AccountSessionStore.setSelectedSiteLocalId(SELECTED_SITE_UNAVAILABLE);
  }

  static async initSelectedSite(): Promise<void> {
    const allSites = await SiteStore.getSites();
    for (const site of allSites) {
      SiteCredentialRegistry.registerSite(site);
    }
    const savedId = await AccountSessionStore.getSelectedSiteLocalId();
    if (savedId !== SELECTED_SITE_UNAVAILABLE) {
      const site = await SiteStore.getSiteByLocalId(savedId);
      if (site !== undefined) {
        await SelectedSiteRepository.updateSite(site);
        return;
      }
    }
    const primaryId = await appPreferencesStore.getNumber(PREF_PRIMARY_SITE_ID, 0);
    if (primaryId > 0) {
      const primary = await SiteStore.getSiteBySiteId(primaryId);
      if (primary !== undefined) {
        await SelectedSiteRepository.updateSite(primary);
        return;
      }
    }
    const sites = await SiteStore.getSites();
    if (sites.length > 0) {
      await SelectedSiteRepository.updateSite(sites[0]);
    }
  }

  static async refreshCurrentSite(): Promise<void> {
    const current = SelectedSiteRepository.selected;
    if (current === undefined) {
      return;
    }
    const fresh = await SiteStore.getSiteByLocalId(current.localId);
    if (fresh !== undefined) {
      SelectedSiteRepository.selected = fresh;
      await SelectedSiteRepository.syncSiteRegistries(fresh);
    } else {
      await SelectedSiteRepository.removeSite();
    }
  }
}