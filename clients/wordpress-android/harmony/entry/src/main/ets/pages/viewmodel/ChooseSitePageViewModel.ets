import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { sitePickerPreferencesStore } from '../../persistence/SitePickerPreferencesStore';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { SiteRepository } from '../../sites/repository/SiteRepository';
import { SiteStore } from '../../sites/SiteStore';

export interface ChooseSiteRecord {
  localId: number;
  name: string;
  homeUrl: string;
  iconUrl: string;
  pinned: boolean;
  recent: boolean;
  selfHosted: boolean;
}

@ObservedV2
export class ChooseSitePageViewModel {
  @Trace sites: ChooseSiteRecord[] = [];
  @Trace query: string = '';
  @Trace mode: string = 'DEFAULT';
  @Trace editingPins: boolean = false;
  @Trace searching: boolean = false;
  @Trace loading: boolean = false;
  @Trace selectedId: number = -1;
  @Trace menuOpen: boolean = false;
  @Trace removingId: number = -1;
  @Trace signedIn: boolean = false;
  @Trace canAddSelfHosted: boolean = false;
  @Trace refreshError: boolean = false;

  private pinnedIds: number[] = [];
  private recentIds: number[] = [];

  async initialize(mode: string = 'DEFAULT'): Promise<void> {
    this.mode = mode;
    this.signedIn = AccountSessionStore.isSignedIn();
    this.canAddSelfHosted = true;
    await this.reloadSites(false);
  }

  async reloadSites(showLoading: boolean): Promise<void> {
    if (showLoading) {
      this.loading = true;
    }
    this.refreshError = false;
    if (this.signedIn && isNetworkAvailable()) {
      await SiteRepository.fetchSitesList();
    }
    const dbSites = await SiteStore.getSites();
    this.pinnedIds = await sitePickerPreferencesStore.getPinnedIds();
    this.recentIds = await sitePickerPreferencesStore.getRecentIds();
    this.sites = dbSites.map((site: SiteRecord) => ChooseSitePageViewModel.toRecord(site, this.pinnedIds, this.recentIds));
    this.loading = false;
    if (!isNetworkAvailable() && showLoading) {
      this.refreshError = true;
    }
  }

  private static toRecord(site: SiteRecord, pinned: number[], recent: number[]): ChooseSiteRecord {
    return {
      localId: site.localId,
      name: site.name,
      homeUrl: site.url,
      iconUrl: site.iconUrl,
      pinned: pinned.indexOf(site.localId) >= 0,
      recent: recent.indexOf(site.localId) >= 0,
      selfHosted: !site.isWpCom && !site.isUsingWpComRestApi
    };
  }

  filtered(): ChooseSiteRecord[] {
    const query = this.query.trim().toLowerCase();
    return this.sites.filter((site: ChooseSiteRecord) =>
      (this.mode !== 'WPCOM_SITES_ONLY' || !site.selfHosted) &&
      (!query || site.name.toLowerCase().includes(query) || site.homeUrl.toLowerCase().includes(query)))
      .sort((a: ChooseSiteRecord, b: ChooseSiteRecord) => this.rank(a) - this.rank(b));
  }

  rank(site: ChooseSiteRecord): number { return site.pinned ? 0 : site.recent ? 1 : 2; }

  async togglePin(id: number): Promise<void> {
    const pinnedSet = new Set<number>(this.pinnedIds);
    if (pinnedSet.has(id)) {
      pinnedSet.delete(id);
    } else {
      pinnedSet.add(id);
    }
    this.pinnedIds = Array.from(pinnedSet);
    await sitePickerPreferencesStore.setPinnedIds(this.pinnedIds);
    this.sites = this.sites.map((site: ChooseSiteRecord) => site.localId === id ? {
      localId: site.localId, name: site.name, homeUrl: site.homeUrl, iconUrl: site.iconUrl,
      pinned: pinnedSet.has(id), recent: site.recent, selfHosted: site.selfHosted
    } : site);
  }

  async selectSite(id: number): Promise<void> {
    this.selectedId = id;
    await sitePickerPreferencesStore.recordRecentSelection(id);
  }

  async remove(id: number): Promise<void> {
    await wordPressRdbStore.deleteSiteByLocalId(id);
    this.pinnedIds = this.pinnedIds.filter((pinnedId: number) => pinnedId !== id);
    this.recentIds = this.recentIds.filter((recentId: number) => recentId !== id);
    await sitePickerPreferencesStore.setPinnedIds(this.pinnedIds);
    await sitePickerPreferencesStore.setRecentIds(this.recentIds);
    this.sites = this.sites.filter((site: ChooseSiteRecord) => site.localId !== id);
    this.removingId = -1;
  }
}