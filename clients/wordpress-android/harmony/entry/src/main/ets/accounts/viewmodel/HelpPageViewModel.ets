import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { bundleManager } from '@kit.AbilityKit';
import { common } from '@kit.AbilityKit';

const KEY_TRACK_NETWORK: string = 'track_network_requests';
const KEY_RETENTION: string = 'track_network_retention';
const KEY_DEBUG_FEATURES: string = 'debug_features_enabled';

@ObservedV2
export class HelpPageViewModel {
  @Trace networkDebugging: boolean = false;
  @Trace tracking: boolean = false;
  @Trace retention: number = 7;
  @Trace debugSettings: boolean = false;
  @Trace version: string = '';

  async load(context: common.UIAbilityContext): Promise<void> {
    this.networkDebugging = await appPreferencesStore.getBoolean(KEY_TRACK_NETWORK, false);
    this.tracking = this.networkDebugging;
    this.retention = await appPreferencesStore.getNumber(KEY_RETENTION, 7);
    this.debugSettings = await appPreferencesStore.getBoolean(KEY_DEBUG_FEATURES, false);
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      this.version = info.versionName ?? '';
    } catch (_e) {
      this.version = '';
    }
    void context;
  }

  async setTracking(enabled: boolean, period: number): Promise<void> {
    this.tracking = enabled;
    this.retention = period;
    this.networkDebugging = enabled;
    await appPreferencesStore.setBoolean(KEY_TRACK_NETWORK, enabled);
    await appPreferencesStore.setNumber(KEY_RETENTION, period);
  }

  async openUrl(context: common.UIAbilityContext, url: string): Promise<void> {
    try {
      await context.openLink(url);
    } catch (_e) {
      // ignore
    }
  }

  forumUrl(): string {
    return 'https://wordpress.org/support/forum/mobile/';
  }

  faqUrl(): string {
    return 'https://apps.wordpress.com/mobile/faq/';
  }
}