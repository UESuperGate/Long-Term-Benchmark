import { JetpackInstallService, RemoteInstallOutcome } from '../jetpack/JetpackInstallService';
import { JetpackSiteSnapshot, resolveSiteFromParams, SiteRouteParams } from '../../sites/repository/SiteRepository';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';

export interface JetpackRemoteInstallParams extends SiteRouteParams {
  source?: string;
  hasAccessToken?: boolean;
  initialState?: string;
}

@ObservedV2
export class JetpackRemoteInstallPageViewModel {
  @Trace state: string = 'initial';
  siteUrl: string = '';
  source: string = '';
  hasAccessToken: boolean = false;
  manualInstallRequired: boolean = false;
  private site: JetpackSiteSnapshot | undefined = undefined;
  private installing: boolean = false;

  initialize(params: JetpackRemoteInstallParams): void {
    this.site = resolveSiteFromParams(params);
    this.siteUrl = this.site?.url ?? params.siteUrl ?? '';
    this.source = params.source ?? '';
    this.hasAccessToken = params.hasAccessToken ?? AccountSessionStore.isSignedIn();
    if (params.initialState === 'installing' || params.initialState === 'done' || params.initialState === 'error') {
      this.state = params.initialState;
    }
  }

  async startInstall(): Promise<void> {
    if (this.installing) return;
    this.installing = true;
    this.manualInstallRequired = false;
    this.state = 'installing';
    if (this.site === undefined) {
      this.state = 'error';
      this.installing = false;
      return;
    }
    const outcome: RemoteInstallOutcome = await JetpackInstallService.remoteInstall(this.site);
    if (outcome.kind === 'success' || outcome.kind === 'already_jetpack') {
      this.state = 'done';
    } else if (outcome.kind === 'manual_install') {
      this.manualInstallRequired = true;
      this.state = 'error';
    } else {
      this.state = 'error';
    }
    this.installing = false;
  }
}