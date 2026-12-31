import {
  FeatureAnnouncementItemModel,
  FeatureAnnouncementPendingAction
} from '../model/FeatureAnnouncementDialog/FeatureAnnouncementTypes';
import { appSettingsRepository } from '../data/AppSettingsRepository';
import { bundleManager } from '@kit.AbilityKit';

@ObservedV2
export class FeatureAnnouncementDialogViewModel {
  @Trace appVersion: string = '';
  @Trace featureItems: FeatureAnnouncementItemModel[] = [];
  @Trace isProgressVisible: boolean = false;
  @Trace isFindOutMoreVisible: boolean = false;
  @Trace pendingAction: FeatureAnnouncementPendingAction = FeatureAnnouncementPendingAction.NONE;
  @Trace detailsUrl: string = '';

  private isStarted: boolean = false;
  private sessionStartMs: number = 0;
  private totalSessionsLengthSec: number = 0;

  start(): void {
    if (this.isStarted) {
      return;
    }
    this.isStarted = true;
    this.isProgressVisible = true;
    this.loadFeatures();
  }

  consumePendingAction(): FeatureAnnouncementPendingAction {
    const action = this.pendingAction;
    this.pendingAction = FeatureAnnouncementPendingAction.NONE;
    return action;
  }

  onCloseDialogButtonPressed(): void {
    this.pendingAction = FeatureAnnouncementPendingAction.DISMISS;
  }

  onFindMoreButtonPressed(): void {
    // TODO(data-layer): Stat.FEATURE_ANNOUNCEMENT_FIND_OUT_MORE_TAPPED
    if (this.detailsUrl.length > 0) {
      this.pendingAction = FeatureAnnouncementPendingAction.OPEN_DETAILS_URL;
    }
  }

  onSessionStarted(): void {
    this.sessionStartMs = Date.now();
  }

  onSessionPaused(): void {
    const timeOnScreenSec = Math.floor((Date.now() - this.sessionStartMs) / 1000);
    this.totalSessionsLengthSec = this.totalSessionsLengthSec + timeOnScreenSec;
  }

  onSessionEnded(): void {
    // TODO(data-layer): Stat.FEATURE_ANNOUNCEMENT_CLOSE_DIALOG_BUTTON_TAPPED with time_on_screen_sec
  }

  private loadFeatures(): void {
    void this.loadFeaturesAsync();
  }

  private async loadFeaturesAsync(): Promise<void> {
    let version = '';
    try {
      const info = await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_METADATA);
      version = info.versionName ?? '';
    } catch (_e) {
      version = '';
    }
    const summary = await appSettingsRepository.fetchFeatureAnnouncement('1', version);
    if (summary === undefined) {
      this.isProgressVisible = false;
      this.featureItems = [];
      this.isFindOutMoreVisible = false;
      return;
    }
    this.appVersion = summary.versionName;
    this.detailsUrl = summary.detailsUrl;
    this.featureItems = summary.detailsUrl.length > 0 ?
      FeatureAnnouncementDialogViewModel.buildMockFeatures() : [];
    this.isFindOutMoreVisible = summary.detailsUrl.length > 0;
    this.isProgressVisible = false;
  }

  private static buildMockFeatures(): FeatureAnnouncementItemModel[] {
    const first = new FeatureAnnouncementItemModel();
    first.title = 'Editor improvements';
    first.subtitle = 'Write and publish faster with an updated block editor experience.';
    first.iconUrl = 'https://s0.wp.com/i/webclip/mipmap-2x.png';
    first.iconBase64 = '';

    const second = new FeatureAnnouncementItemModel();
    second.title = 'Reader updates';
    second.subtitle = 'Discover and follow sites with a refreshed reader layout.';
    second.iconUrl = 'https://s0.wp.com/i/webclip/mipmap-2x.png';
    second.iconBase64 = '';

    const list: FeatureAnnouncementItemModel[] = [];
    list.push(first);
    list.push(second);
    return list;
  }
}