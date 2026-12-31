import { bundleManager } from '@kit.AbilityKit';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { accountLocalStore } from '../../persistence/AccountLocalStore';
import {
  PREF_EXPERIMENTAL_NETWORK_DEBUGGING,
  PREF_IS_TRACK_NETWORK_REQUESTS_ENABLED,
  PREF_TRACK_NETWORK_REQUESTS_RETENTION_PERIOD
} from '../../persistence/SupportPreferenceKeys';

@ObservedV2
export class SupportPageViewModel {
  @Trace loggedIn: boolean = false;
  @Trace userName: string = '';
  @Trace userEmail: string = '';
  @Trace avatarUrl: string = '';
  @Trace showUnifiedSupport: boolean = false;
  @Trace showNetworkDebugging: boolean = false;
  @Trace tracking: boolean = false;
  @Trace selectedPeriod: number = 0;
  @Trace dialog: string = '';
  @Trace appVersion: string = '';

  async refresh(): Promise<void> {
    await AccountSessionStore.hydrate();
    this.loggedIn = AccountSessionStore.isSignedIn();
    const account = await accountLocalStore.load();
    const display = account.displayName.length > 0 ? account.displayName : account.userName;
    this.userName = display;
    this.userEmail = account.email;
    this.avatarUrl = '';
    this.showUnifiedSupport = this.loggedIn && SupportPageViewModel.isJetpackBuild();
    const debugging = await appPreferencesStore.getBoolean(PREF_EXPERIMENTAL_NETWORK_DEBUGGING, false);
    this.showNetworkDebugging = debugging;
    this.tracking = await appPreferencesStore.getBoolean(PREF_IS_TRACK_NETWORK_REQUESTS_ENABLED, false);
    let period = await appPreferencesStore.getNumber(PREF_TRACK_NETWORK_REQUESTS_RETENTION_PERIOD, 0);
    if (period < 0 || period > 3) {
      period = 0;
    }
    this.selectedPeriod = period;
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      this.appVersion = info.versionName ?? '';
    } catch (_e) {
      this.appVersion = '';
    }
  }

  private static isJetpackBuild(): boolean {
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
      const name = (info.name ?? '').toLowerCase();
      return name.includes('jetpack');
    } catch (_e) {
      return true;
    }
  }

  toggleTracking(): void {
    this.dialog = this.tracking ? 'disable' : 'enable';
  }

  dismissDialog(): void {
    this.dialog = '';
  }

  async confirmTracking(): Promise<void> {
    if (this.dialog === 'enable') {
      await appPreferencesStore.setNumber(PREF_TRACK_NETWORK_REQUESTS_RETENTION_PERIOD, this.selectedPeriod);
      await appPreferencesStore.setBoolean(PREF_IS_TRACK_NETWORK_REQUESTS_ENABLED, true);
      this.tracking = true;
    } else if (this.dialog === 'disable') {
      await appPreferencesStore.setBoolean(PREF_IS_TRACK_NETWORK_REQUESTS_ENABLED, false);
      this.tracking = false;
    }
    this.dialog = '';
  }

  retentionSummary(): Resource {
    if (this.selectedPeriod === 1) {
      return $r('app.string.network_requests_retention_one_day');
    }
    if (this.selectedPeriod === 2) {
      return $r('app.string.network_requests_retention_one_week');
    }
    if (this.selectedPeriod === 3) {
      return $r('app.string.network_requests_retention_until_cleared');
    }
    return $r('app.string.network_requests_retention_one_hour');
  }
}