import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { PREF_SHARE_LAST_USED_BLOG_ID } from '../../persistence/AppPreferenceKeys';
import { SiteStore } from '../../sites/SiteStore';
import { ShareIntentMediaImporter } from '../../sharing/ShareIntentMediaImporter';
import { ParsedShareIntent, ShareIntentSession } from '../../sharing/ShareIntentSession';
import { ShareChooserSite } from './ShareIntentReceiverPage2ViewModel';
import { SiteRecord } from '../../persistence/model/SiteRecord';

export interface SharedContentInput {
  signedIn?: boolean;
  siteIds?: number[];
  sites?: ShareChooserSite[];
  lastUsedSiteId?: number;
  mimeType?: string;
  action?: string;
  text?: string;
  subject?: string;
  mediaUris?: string[];
}

@ObservedV2
export class ShareIntentReceiverPageViewModel {
  @Trace state: string = 'loading';
  @Trace lastUsedSiteId: number = -1;
  input: SharedContentInput = {};
  private mediaList: string[] = [];

  async loadFromSession(context: common.UIAbilityContext): Promise<void> {
    const want = ShareIntentSession.getWant();
    if (want === undefined) {
      this.state = 'loading';
      return;
    }
    const parsed = ShareIntentSession.parseWant(want);
    if (parsed === undefined) {
      this.state = 'loading';
      return;
    }
    await this.processShare(context, parsed);
  }

  async reloadAfterLogin(context: common.UIAbilityContext): Promise<void> {
    await this.loadFromSession(context);
  }

  private async processShare(context: common.UIAbilityContext, parsed: ParsedShareIntent): Promise<void> {
    this.mediaList = [];
    const signedIn = await SiteStore.isSignedInWPComOrHasWPOrgSite();
    const sites = await SiteStore.getSites();
    const chooserSites: ShareChooserSite[] = [];
    for (let i = 0; i < sites.length; i++) {
      const site = sites[i];
      const row: ShareChooserSite = {
        localId: site.localId,
        name: site.name,
        domain: SiteStore.siteDomain(site.url),
        iconUrl: site.iconUrl ?? ''
      };
      chooserSites.push(row);
    }
    this.lastUsedSiteId =
      await appPreferencesStore.getNumber(PREF_SHARE_LAST_USED_BLOG_ID, -1);

    if (parsed.streamUris.length > 0) {
      const mimeTypes = parsed.streamUris.map((_uri: string) => parsed.mimeType);
      const imported = await ShareIntentMediaImporter.importUris(context, parsed.streamUris, mimeTypes);
      this.mediaList = imported.localUris;
      if (imported.anyFailed) {
        promptAction.showToast({
          message: $r('app.string.error_media_could_not_share_media_from_device'),
          duration: 4000
        });
      }
    }

    this.input = {
      signedIn: signedIn,
      sites: chooserSites,
      siteIds: sites.map((s) => s.localId),
      lastUsedSiteId: this.lastUsedSiteId,
      mimeType: parsed.mimeType,
      action: parsed.action,
      text: parsed.text,
      subject: parsed.subject,
      mediaUris: [...this.mediaList]
    };

    if (!signedIn) {
      this.state = 'login';
    } else if (sites.length === 0) {
      this.state = 'noSite';
    } else if (sites.length === 1 && parsed.mimeType === 'text/plain') {
      this.state = 'direct';
    } else {
      this.state = 'chooser';
    }
  }

  async persistLastUsedSite(siteLocalId: number): Promise<void> {
    await appPreferencesStore.setNumber(PREF_SHARE_LAST_USED_BLOG_ID, siteLocalId);
    this.lastUsedSiteId = siteLocalId;
    this.input.lastUsedSiteId = siteLocalId;
  }

  async resolveSiteForShare(siteLocalId: number): Promise<boolean> {
    const site = await SiteStore.getSiteByLocalId(siteLocalId);
    return site !== undefined;
  }

  showNoSiteToastAndClose(onClose: () => void): void {
    promptAction.showToast({
      message: $r('app.string.cant_share_no_blog'),
      duration: 4000
    });
    onClose();
  }
}