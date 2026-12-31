import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { JetpackSiteSnapshot, resolveSiteFromParams } from '../../sites/repository/SiteRepository';
import { ThemeRecord, ThemeWebActionType, ThemeWebRouteParams } from '../model/ThemeRecord';
import { ThemeRepository } from '../repository/ThemeRepository';
import { buildThemeWebUrl } from '../util/ThemeWebUrlBuilder';

export const WPCOM_LOGIN_URL: string = 'https://wordpress.com/wp-login.php';

@ObservedV2
export class ThemeWebPageViewModel {
  @Trace title: string = '';
  @Trace url: string = '';
  @Trace loading: boolean = true;
  @Trace failed: boolean = false;
  @Trace showActivate: boolean = false;
  @Trace useInAppWeb: boolean = true;
  @Trace authUrl: string = '';
  @Trace themeId: string = '';
  private theme: ThemeRecord | undefined = undefined;
  private site: JetpackSiteSnapshot | undefined = undefined;

  async start(params: ThemeWebRouteParams | undefined): Promise<boolean> {
    this.site = resolveSiteFromParams(params);
    if (!params || params.themeId.length === 0 || !this.site) {
      return false;
    }
    this.themeId = params.themeId;
    if (params.themeJson && params.themeJson.length > 0) {
      try {
        this.theme = JSON.parse(params.themeJson) as ThemeRecord;
      } catch (_e) {
        this.theme = undefined;
      }
    }
    if (!this.theme) {
      this.theme = await ThemeRepository.findThemeForSite(this.site, params.themeId);
    }
    if (!this.theme) {
      return false;
    }
    const isPremium = !this.theme.free;
    const action: ThemeWebActionType = params.actionType;
    const built = buildThemeWebUrl(this.site, this.theme, action, isPremium);
    if (built === undefined || built.length === 0) {
      return false;
    }
    this.title = this.theme.name;
    this.url = built;
    this.showActivate = this.theme.free && !this.theme.active;
    if (action === 'PREVIEW' || !this.theme.wpComTheme) {
      this.useInAppWeb = false;
    } else {
      this.useInAppWeb = true;
      this.authUrl = this.site.isJetpackConnected ? WPCOM_LOGIN_URL :
        (this.site.loginUrl.length > 0 ? this.site.loginUrl : `${this.site.url.replace(/\/$/, '')}/wp-login.php`);
    }
    return true;
  }

  hasAccessToken(): boolean {
    return AccountSessionStore.isSignedIn() && AccountSessionStore.getAccessToken().length > 0;
  }

  activationThemeId(): string {
    return this.themeId;
  }
}