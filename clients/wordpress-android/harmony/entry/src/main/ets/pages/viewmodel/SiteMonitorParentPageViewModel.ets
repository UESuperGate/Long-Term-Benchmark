import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { SelectedSiteRepository } from '../../sites/SelectedSiteRepository';
import { WpComAuthProvider } from '../../connectivity/WpComAuthProvider';
import { WpAuthenticationKind } from '../../connectivity/model/WpNetworkTypes';

export interface SiteMonitorArguments {
  ARG_SITE_MONITOR_TYPE_KEY?: string;
}

@ObservedV2
export class SiteMonitorParentPageViewModel {
  @Trace selectedTab: number = 0;
  @Trace metricsState: string = 'preparing';
  @Trace phpState: string = 'preparing';
  @Trace webState: string = 'preparing';

  initialize(args: SiteMonitorArguments | undefined): void {
    const initial = args?.ARG_SITE_MONITOR_TYPE_KEY;
    this.selectedTab = initial === 'PHP_LOGS' ? 1 : initial === 'WEB_SERVER_LOGS' ? 2 : 0;
    this.prepareTabs().then(() => {});
  }

  private async prepareTabs(): Promise<void> {
    const site = SelectedSiteRepository.getSelectedSite();
    const auth = WpComAuthProvider.resolveAuth();
    const ok = site !== undefined && AccountSessionStore.isSignedIn() &&
      auth.kind === WpAuthenticationKind.BEARER && isNetworkAvailable();
    const next = ok ? 'loaded' : 'error';
    this.metricsState = next;
    this.phpState = next;
    this.webState = next;
  }

  state(): string {
    return this.selectedTab === 0 ? this.metricsState : this.selectedTab === 1 ? this.phpState : this.webState;
  }

  selectTab(index: number): void { this.selectedTab = index; }

  retry(): void {
    this.prepareTabs().then(() => {});
  }
}