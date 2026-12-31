import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { SiteSettingsRecord } from '../model/SiteSettingsRecord';
import { siteSettingsRepository } from '../repository/SiteSettingsRepository';

@ObservedV2
export class SiteSettingsPageViewModel {
  @Trace settings: SiteSettingsRecord = new SiteSettingsRecord();
  @Trace offline: boolean = false;
  @Trace fetchError: boolean = false;
  @Trace loading: boolean = true;
  @Trace toastKey: string = '';

  site: SiteRecord | undefined = undefined;
  private remoteLoaded: boolean = false;

  async initialize(site: SiteRecord | undefined): Promise<void> {
    this.site = site;
    if (site === undefined) {
      this.toastKey = 'blog_not_found';
      return;
    }
    if (!isNetworkAvailable()) {
      this.offline = true;
      this.toastKey = 'no_network_message';
      return;
    }
    const cached = await siteSettingsRepository.loadCached(site.localId);
    this.settings = siteSettingsRepository.seedFromSite(site, cached);
    this.loading = false;
    await this.scheduleRemoteFetch();
  }

  private async scheduleRemoteFetch(): Promise<void> {
    if (this.remoteLoaded || this.site === undefined) {
      return;
    }
    await new Promise<void>((resolve: () => void) => {
      setTimeout(() => resolve(), 1000);
    });
    if (!isNetworkAvailable() || this.site === undefined) {
      return;
    }
  await this.refreshRemote();
  }

  async refreshRemote(): Promise<void> {
    if (this.site === undefined) {
      return;
    }
    if (!this.site.isWpCom && !this.site.isUsingWpComRestApi) {
      this.remoteLoaded = true;
      return;
    }
    try {
      this.settings = await siteSettingsRepository.fetchRemoteWpComSettings(this.site);
      this.fetchError = false;
      this.remoteLoaded = true;
    } catch (_e) {
      this.fetchError = true;
      this.toastKey = 'error_fetch_remote_site_settings';
    }
  }

  async applyTextField(field: 'title' | 'tagline' | 'address', value: string): Promise<boolean> {
    if (!isNetworkAvailable() || this.site === undefined) {
      return false;
    }
    const patch: Record<string, string> = {};
    if (field === 'title') {
      patch['blogname'] = value;
      this.settings.title = value;
    } else if (field === 'tagline') {
      patch['blogdescription'] = value;
      this.settings.tagline = value;
    } else {
      this.settings.address = value;
      await siteSettingsRepository.saveCached(this.settings);
      return true;
    }
    try {
      await siteSettingsRepository.postWpComSettings(this.site, patch);
      if (field === 'title') {
        const updated: SiteRecord = {
          localId: this.site.localId,
          siteId: this.site.siteId,
          name: value,
          url: this.site.url,
          iconUrl: this.site.iconUrl,
          isWpCom: this.site.isWpCom,
          isUsingWpComRestApi: this.site.isUsingWpComRestApi,
          wpApiRestUrl: this.site.wpApiRestUrl,
          apiRestUsername: this.site.apiRestUsername,
          apiRestPassword: this.site.apiRestPassword
        };
        await wordPressRdbStore.upsertSite(updated);
        this.site = updated;
      }
      return true;
    } catch (_e) {
      this.toastKey = 'error_post_remote_site_settings';
      return false;
    }
  }

  async checkPurchasesBeforeDelete(): Promise<'active' | 'none' | 'error'> {
    if (this.site === undefined) {
      return 'error';
    }
    try {
      const active = await siteSettingsRepository.fetchActivePurchases(this.site);
      return active ? 'active' : 'none';
    } catch (_e) {
      this.toastKey = 'purchases_request_error';
      return 'error';
    }
  }
}