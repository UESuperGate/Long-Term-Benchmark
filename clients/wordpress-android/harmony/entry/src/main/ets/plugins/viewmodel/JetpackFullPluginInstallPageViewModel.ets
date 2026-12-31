import { JetpackInstallService } from '../jetpack/JetpackInstallService';
import { JetpackSiteSnapshot, resolveSiteFromParams, SiteRouteParams } from '../../sites/repository/SiteRepository';

export interface JetpackFullPluginInstallParams extends SiteRouteParams {
  initialState?: string;
}

@ObservedV2
export class JetpackFullPluginInstallPageViewModel {
  @Trace state: string = 'initial';
  siteUrl: string = '';
  private site: JetpackSiteSnapshot | undefined = undefined;
  private installing: boolean = false;

  initialize(params: JetpackFullPluginInstallParams): void {
    this.site = resolveSiteFromParams(params);
    this.siteUrl = this.site?.url ?? params.siteUrl ?? '';
    if (params.initialState === 'installing' || params.initialState === 'done' || params.initialState === 'error') {
      this.state = params.initialState;
    }
  }

  async install(): Promise<void> {
    if (this.installing) return;
    this.installing = true;
    this.state = 'installing';
    if (this.site === undefined) {
      this.state = 'error';
      this.installing = false;
      return;
    }
    const ok = await JetpackInstallService.installFullJetpackPlugin(this.site);
    this.state = ok ? 'done' : 'error';
    this.installing = false;
  }
}