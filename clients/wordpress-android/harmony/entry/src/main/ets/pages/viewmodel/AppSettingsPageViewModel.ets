import {
  appSettingsRepository,
  KEY_APP_THEME,
  KEY_IMAGE_OPTIMIZE,
  KEY_IMAGE_QUALITY,
  KEY_IMAGE_WIDTH,
  KEY_OPEN_JETPACK_LINKS,
  KEY_SEND_CRASH,
  KEY_STRIP_LOCATION,
  KEY_VIDEO_OPTIMIZE,
  KEY_VIDEO_QUALITY,
  KEY_VIDEO_WIDTH
} from '../../support/data/AppSettingsRepository';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { WpNetworkMonitor } from '../../connectivity/WpNetworkMonitor';
import { bundleManager } from '@kit.AbilityKit';

const WP_ANDROID_APP_ID: string = '1';

@ObservedV2
export class AppSettingsPageViewModel {
  @Trace optimizeImage: boolean = true;
  @Trace optimizeVideo: boolean = false;
  @Trace stripLocation: boolean = false;
  @Trace usage: boolean = true;
  @Trace crashes: boolean = true;
  @Trace openLinks: boolean = false;
  @Trace showOpenLinks: boolean = false;
  @Trace showWhatsNew: boolean = false;
  @Trace appearance: number = 0;
  @Trace imageWidth: number = 2048;
  @Trace imageQuality: number = 85;
  @Trace videoWidth: number = 1920;
  @Trace videoQuality: number = 85;
  @Trace whatsNewVersion: string = '';
  @Trace whatsNewUrl: string = '';
  @Trace privacyVisible: boolean = false;
  @Trace accountSettingsError: string = '';
  @Trace postSettingsError: boolean = false;
  @Trace localeSummary: string = '';
  private started: boolean = false;

  async onPageVisible(showPrivacySettings: boolean): Promise<void> {
    this.privacyVisible = showPrivacySettings;
    await this.reloadLocal();
    if (!this.started) {
      this.started = true;
      void this.syncRemoteAccountSettings();
      void this.refreshAnnouncement();
    } else {
      void this.syncRemoteAccountSettings();
    }
  }

  async reloadLocal(): Promise<void> {
    const prefs = await appSettingsRepository.loadLocalMediaPrefs();
    this.optimizeImage = prefs.imageOptimize as boolean;
    this.imageWidth = prefs.imageWidth as number;
    this.imageQuality = prefs.imageQuality as number;
    this.optimizeVideo = prefs.videoOptimize as boolean;
    this.videoWidth = prefs.videoWidth as number;
    this.videoQuality = prefs.videoQuality as number;
    this.stripLocation = prefs.stripLocation as boolean;
    this.openLinks = prefs.openJetpackLinks as boolean;
    this.usage = prefs.sendUsage as boolean;
    this.crashes = prefs.sendCrash as boolean;
    this.appearance = prefs.themeIndex as number;
    this.showOpenLinks = true;
  }

  async syncRemoteAccountSettings(): Promise<void> {
    this.accountSettingsError = '';
    if (!AccountSessionStore.isSignedIn()) {
      return;
    }
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      return;
    }
    const result = await appSettingsRepository.syncAccountUsageOptOut();
    if (result === 'ok') {
      const prefs = await appSettingsRepository.loadLocalMediaPrefs();
      this.usage = prefs.sendUsage as boolean;
    } else if (result === 'auth') {
      this.accountSettingsError = 'error_disabled_apis';
    } else if (result === 'error') {
      this.accountSettingsError = 'error_fetch_account_settings';
    }
  }

  async refreshAnnouncement(): Promise<void> {
    let version = '';
    try {
      const info = await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_METADATA);
      version = info.versionName ?? '';
    } catch (_e) {
      version = '';
    }
    const summary = await appSettingsRepository.fetchFeatureAnnouncement(WP_ANDROID_APP_ID, version);
    if (summary !== undefined && summary.versionName.length > 0) {
      this.showWhatsNew = true;
      this.whatsNewVersion = summary.versionName;
      this.whatsNewUrl = summary.detailsUrl;
    } else {
      this.showWhatsNew = false;
      this.whatsNewVersion = '';
      this.whatsNewUrl = '';
    }
  }

  async setUsage(enabled: boolean): Promise<void> {
    if (enabled === this.usage) {
      return;
    }
    const result = await appSettingsRepository.postUsageStats(enabled);
    if (result === 'ok' || result === 'skipped') {
      this.usage = enabled;
      this.postSettingsError = false;
    } else if (result === 'auth') {
      this.accountSettingsError = 'error_disabled_apis';
    } else {
      this.postSettingsError = true;
    }
  }

  async setCrashes(enabled: boolean): Promise<void> {
    this.crashes = enabled;
    await appSettingsRepository.saveBoolean(KEY_SEND_CRASH, enabled);
  }

  async setOptimizeImage(enabled: boolean): Promise<void> {
    this.optimizeImage = enabled;
    await appSettingsRepository.saveBoolean(KEY_IMAGE_OPTIMIZE, enabled);
  }

  async setStripLocation(enabled: boolean): Promise<void> {
    this.stripLocation = enabled;
    await appSettingsRepository.saveBoolean(KEY_STRIP_LOCATION, enabled);
  }

  async setOpenJetpackLinks(enabled: boolean): Promise<void> {
    this.openLinks = enabled;
    await appSettingsRepository.saveBoolean(KEY_OPEN_JETPACK_LINKS, enabled);
  }

  async setAppearance(index: number): Promise<void> {
    this.appearance = index;
    await appSettingsRepository.saveNumber(KEY_APP_THEME, index);
  }

  async setImageWidth(value: number): Promise<void> {
    this.imageWidth = value;
    await appSettingsRepository.saveNumber(KEY_IMAGE_WIDTH, value);
  }

  async setImageQuality(value: number): Promise<void> {
    this.imageQuality = value;
    await appSettingsRepository.saveNumber(KEY_IMAGE_QUALITY, value);
  }

  async setVideoOptimize(enabled: boolean): Promise<void> {
    this.optimizeVideo = enabled;
    await appSettingsRepository.saveBoolean(KEY_VIDEO_OPTIMIZE, enabled);
  }

  async setVideoWidth(value: number): Promise<void> {
    this.videoWidth = value;
    await appSettingsRepository.saveNumber(KEY_VIDEO_WIDTH, value);
  }

  async setVideoQuality(value: number): Promise<void> {
    this.videoQuality = value;
    await appSettingsRepository.saveNumber(KEY_VIDEO_QUALITY, value);
  }

  showPrivacyLayer(): void {
    this.privacyVisible = true;
  }

  hidePrivacyLayer(): void {
    this.privacyVisible = false;
  }
}