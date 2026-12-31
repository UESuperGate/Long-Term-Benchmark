import { JetpackSiteSnapshot, resolveSiteFromParams, SiteRouteParams } from '../../sites/repository/SiteRepository';
import { ThemeRecord, ThemeWebActionType } from '../model/ThemeRecord';
import { ThemeRepository } from '../repository/ThemeRepository';
import { buildJetpackSiteThemeList, buildWpComSiteThemeList } from '../util/ThemeListBuilder';

export interface ThemeBrowserPageParams extends SiteRouteParams {
  planId?: number;
}

export interface ThemeActivationSuccess {
  themeName: string;
  authorName: string;
}

@ObservedV2
export class ThemeBrowserPageViewModel {
  @Trace site: JetpackSiteSnapshot | undefined = undefined;
  @Trace planId: number = 0;
  @Trace currentThemeId: string = '';
  @Trace currentThemeName: string = '';
  @Trace refreshing: boolean = false;
  @Trace successDialog: ThemeActivationSuccess | undefined = undefined;
  @Trace statusMessage: ResourceStr | undefined = undefined;
  private fetchingInstalled: boolean = false;

  async initialize(params: ThemeBrowserPageParams | undefined): Promise<boolean> {
    const site = resolveSiteFromParams(params);
    if (!site) {
      return false;
    }
    this.site = site;
    this.planId = params?.planId ?? 0;
    await ThemeRepository.loadWpComCatalogFromDb();
    await ThemeRepository.loadSiteThemesFromDb(site.localId);
    if (site.isJetpackConnected && site.isUsingWpComRestApi) {
      await this.refreshInstalledIfNeeded();
    }
    await this.fetchWpComIfTimedOut(false);
    await this.fetchCurrentTheme();
    return true;
  }

  async onResume(): Promise<void> {
    await this.fetchCurrentTheme();
  }

  async fetchCurrentTheme(): Promise<void> {
    if (!this.site) {
      return;
    }
    const result = await ThemeRepository.fetchCurrentTheme(this.site);
    if (result.ok && result.theme) {
      this.currentThemeId = result.theme.themeId;
      this.currentThemeName = result.theme.name.length > 0 ? result.theme.name : '';
    } else if (!result.ok) {
      this.statusMessage = $r('app.string.theme_fetch_failed');
    }
  }

  private async fetchWpComIfTimedOut(force: boolean): Promise<void> {
    const result = await ThemeRepository.fetchWpComThemes(force);
    if (!result.ok) {
      this.statusMessage = $r('app.string.theme_fetch_failed');
    }
  }

  private async refreshInstalledIfNeeded(): Promise<void> {
    if (!this.site || this.fetchingInstalled) {
      return;
    }
    this.fetchingInstalled = true;
    const result = await ThemeRepository.fetchInstalledThemes(this.site);
    this.fetchingInstalled = false;
    if (!result.ok) {
      this.statusMessage = $r('app.string.theme_fetch_failed');
    }
  }

  async onSwipeRefresh(): Promise<void> {
    if (!this.site) {
      return;
    }
    this.refreshing = true;
    await this.refreshInstalledIfNeeded();
    await this.fetchWpComIfTimedOut(true);
    this.refreshing = false;
  }

  endRefresh(): void {
    this.refreshing = false;
  }

  buildThemeList(): ThemeRecord[] {
    const wpCom = ThemeRepository.getWpComThemes();
    if (!this.site) {
      return wpCom;
    }
    if (this.site.isWpCom) {
      return buildWpComSiteThemeList(wpCom, this.currentThemeId, this.planId);
    }
    return buildJetpackSiteThemeList(wpCom, [], this.currentThemeId);
  }

  async buildThemeListWithSiteThemes(): Promise<ThemeRecord[]> {
    if (!this.site) {
      return [];
    }
    const wpCom = ThemeRepository.getWpComThemes();
    const siteThemes = await ThemeRepository.loadSiteThemesFromDb(this.site.localId);
    if (this.site.isWpCom) {
      return buildWpComSiteThemeList(wpCom, this.currentThemeId, this.planId);
    }
    return buildJetpackSiteThemeList(wpCom, siteThemes, this.currentThemeId);
  }

  async activateTheme(themeId: string): Promise<void> {
    if (!this.site) {
      return;
    }
    if (!this.site.isUsingWpComRestApi) {
      return;
    }
    let theme = await ThemeRepository.getInstalledThemeByIdAsync(this.site.localId, themeId);
    if (!theme) {
      theme = ThemeRepository.getWpComThemeById(themeId);
      if (!theme) {
        return;
      }
      if (this.site.isJetpackConnected) {
        const installResult = await ThemeRepository.installTheme(this.site, theme);
        if (!installResult.ok || !installResult.theme) {
          this.statusMessage = $r('app.string.theme_activation_error');
          return;
        }
        await this.activateTheme(installResult.theme.themeId);
        return;
      }
    }
    if (!theme) {
      return;
    }
    const activateResult = await ThemeRepository.activateTheme(this.site, theme);
    if (!activateResult.ok) {
      this.statusMessage = $r('app.string.theme_activation_error');
      return;
    }
    const active = await ThemeRepository.getActiveThemeForSite(this.site.localId);
    if (active) {
      this.currentThemeId = active.themeId;
      this.currentThemeName = active.name;
      this.successDialog = { themeName: active.name, authorName: active.authorName };
    }
  }

  async resolveThemeForWeb(themeId: string | undefined, markCurrent: boolean): Promise<ThemeRecord | undefined> {
    if (!this.site || themeId === undefined || themeId.length === 0) {
      if (markCurrent && this.currentThemeId.length > 0) {
        return await ThemeRepository.findThemeForSite(this.site!, this.currentThemeId);
      }
      return undefined;
    }
    const theme = await ThemeRepository.findThemeForSite(this.site, themeId);
    if (theme && markCurrent) {
      theme.active = theme.themeId === this.currentThemeId;
    }
    return theme;
  }

  clearStatus(): void {
    this.statusMessage = undefined;
  }

  dismissSuccess(): void {
    this.successDialog = undefined;
  }

  themeWebTypeForAction(action: string): ThemeWebActionType {
    switch (action) {
      case 'customize':
        return 'PREVIEW';
      case 'demo':
        return 'DEMO';
      case 'details':
        return 'DETAILS';
      case 'support':
        return 'SUPPORT';
      default:
        return 'DEMO';
    }
  }
}