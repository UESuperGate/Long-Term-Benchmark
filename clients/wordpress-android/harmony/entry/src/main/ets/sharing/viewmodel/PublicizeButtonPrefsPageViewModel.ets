import { promptAction } from '@kit.ArkUI';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { SiteRepository } from '../../sites/repository/SiteRepository';
import { PublicizeApi } from '../data/PublicizeApi';
import { SiteSharingSettingsCache } from '../data/SiteSharingSettingsCache';
import { PublicizeAnalytics } from '../PublicizeAnalytics';
import {
  PUBLICIZE_HIDDEN,
  PUBLICIZE_VISIBLE,
  PublicizeButtonModel,
  SiteSharingSettingsModel,
  TWITTER_SERVICE_ID
} from '../model/PublicizeModels';
import { AppLog } from '../../support/logging/AppLog';
import { AppLogTag } from '../../support/logging/AppLogTag';

const FETCH_DELAY_MS: number = 1000;

@ObservedV2
export class PublicizeButtonPrefsPageViewModel {
  @Trace loading: boolean = true;
  @Trace sharingModuleEnabled: boolean = true;
  @Trace showTwitterField: boolean = false;
  @Trace sharingIds: string[] = [];
  @Trace moreIds: string[] = [];
  @Trace allButtons: PublicizeButtonModel[] = [];
  @Trace settings: SiteSharingSettingsModel = new SiteSharingSettingsModel();
  @Trace fatalError: string = '';

  onCloseHost: () => void = () => {};

  private siteId: number = 0;
  private firstCreate: boolean = true;

  async onPageAppear(paramsSiteId?: number, restored?: boolean): Promise<void> {
    const site = SiteRepository.getSelectedSite();
    if (site === undefined || site.siteId <= 0) {
      await promptAction.showToast({ message: $r('app.string.blog_not_found') });
      this.onCloseHost();
      return;
    }
    if (!isNetworkAvailable()) {
      await promptAction.showToast({ message: $r('app.string.no_network_title') });
      this.onCloseHost();
      return;
    }
    this.siteId = paramsSiteId ?? site.siteId;
    const cached = SiteSharingSettingsCache.getLocal(this.siteId);
    if (cached !== undefined) {
      this.settings = cached;
      this.applySettingsToUi();
    }
    const shouldRemote = restored !== true && this.firstCreate;
    this.firstCreate = false;
    await this.loadSharingButtons();
    await this.loadSettingsLocalThenRemote(shouldRemote);
  }

  private applySettingsToUi(): void {
    this.sharingModuleEnabled = this.settings.sharingModuleEnabled;
    this.refreshTwitterVisibility();
  }

  private async loadSettingsLocalThenRemote(shouldFetchRemote: boolean): Promise<void> {
    try {
      if (shouldFetchRemote) {
        await new Promise<void>((resolve) => setTimeout(resolve, FETCH_DELAY_MS));
        const remote = await PublicizeApi.fetchSiteSharingSettings(this.siteId);
        this.settings = remote;
        SiteSharingSettingsCache.put(this.siteId, remote);
        this.applySettingsToUi();
      } else if (this.settings.sharingLabel.length === 0) {
        const remote = await PublicizeApi.fetchSiteSharingSettings(this.siteId);
        this.settings = remote;
        SiteSharingSettingsCache.put(this.siteId, remote);
        this.applySettingsToUi();
      }
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
      await promptAction.showToast({ message: $r('app.string.error_fetch_remote_site_settings') });
      this.onCloseHost();
    } finally {
      this.loading = false;
    }
  }

  private async loadSharingButtons(): Promise<void> {
    try {
      const buttons = await PublicizeApi.fetchSharingButtons(this.siteId);
      this.applyButtons(buttons);
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
    }
  }

  private applyButtons(buttons: PublicizeButtonModel[]): void {
    this.allButtons = buttons;
    const sharing: string[] = [];
    const more: string[] = [];
    for (let i = 0; i < buttons.length; i++) {
      const b = buttons[i];
      if (b.enabled && b.visibility === PUBLICIZE_VISIBLE) {
        sharing.push(b.id);
      } else if (b.enabled && b.visibility === PUBLICIZE_HIDDEN) {
        more.push(b.id);
      }
    }
    this.sharingIds = sharing;
    this.moreIds = more;
    this.refreshTwitterVisibility();
  }

  async onSharingSelectionChanged(ids: string[], fromSharingList: boolean): Promise<void> {
    let sharing = ids;
    let more = this.moreIds.slice();
    if (fromSharingList) {
      more = PublicizeButtonPrefsPageViewModel.removeOverlap(more, sharing);
      PublicizeAnalytics.trackSharingButtonsChanged();
    } else {
      sharing = PublicizeButtonPrefsPageViewModel.removeOverlap(sharing, more);
      PublicizeAnalytics.trackMoreSharingButtonsChanged();
    }
    this.sharingIds = sharing;
    this.moreIds = more;
    const payload = PublicizeButtonPrefsPageViewModel.buildButtonPayload(this.allButtons, sharing, more);
    try {
      const updated = await PublicizeApi.saveSharingButtons(this.siteId, payload);
      this.applyButtons(updated);
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
    }
    await this.persistSiteSettings();
  }

  async onSettingsFieldChanged(): Promise<void> {
    await this.persistSiteSettings();
  }

  async onTwitterUsernameChanged(value: string): Promise<void> {
    let username = value;
    if (username.startsWith('@')) {
      username = username.substring(1);
    }
    this.settings.twitterUsername = username;
    await this.persistSiteSettings();
  }

  private async persistSiteSettings(): Promise<void> {
    try {
      await PublicizeApi.saveSiteSharingSettings(this.siteId, this.settings);
      SiteSharingSettingsCache.put(this.siteId, this.settings);
    } catch (e) {
      AppLog.e(AppLogTag.SUPPORT, String(e));
      await promptAction.showToast({ message: $r('app.string.error_post_remote_site_settings') });
    }
  }

  private refreshTwitterVisibility(): void {
    let show = false;
    for (let i = 0; i < this.allButtons.length; i++) {
      const b = this.allButtons[i];
      if (b.id === TWITTER_SERVICE_ID && b.enabled) {
        show = true;
        break;
      }
    }
    this.showTwitterField = show;
  }

  private static removeOverlap(base: string[], remove: string[]): string[] {
    const out: string[] = [];
    for (let i = 0; i < base.length; i++) {
      if (!remove.includes(base[i])) {
        out.push(base[i]);
      }
    }
    return out;
  }

  private static buildButtonPayload(all: PublicizeButtonModel[], sharing: string[], more: string[]): PublicizeButtonModel[] {
    const out: PublicizeButtonModel[] = [];
    for (let i = 0; i < all.length; i++) {
      const src = all[i];
      const copy = new PublicizeButtonModel();
      copy.id = src.id;
      copy.name = src.name;
      copy.shortName = src.shortName;
      copy.custom = src.custom;
      copy.genericon = src.genericon;
      if (sharing.includes(src.id)) {
        copy.enabled = true;
        copy.visibility = PUBLICIZE_VISIBLE;
      } else if (more.includes(src.id)) {
        copy.enabled = true;
        copy.visibility = PUBLICIZE_HIDDEN;
      } else {
        copy.enabled = false;
        copy.visibility = PUBLICIZE_HIDDEN;
      }
      out.push(copy);
    }
    return out;
  }
}