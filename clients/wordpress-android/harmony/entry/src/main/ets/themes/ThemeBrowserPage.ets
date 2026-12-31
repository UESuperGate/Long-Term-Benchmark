import { ThemeBrowserContent, ThemeBrowserContentCallbacks } from './components/ThemeBrowserContent';
import { ThemeRecord } from './model/ThemeRecord';
import { ThemeBrowserPageParams, ThemeBrowserPageViewModel } from './viewmodel/ThemeBrowserPageViewModel';
import { buildThemeWebUrl } from './util/ThemeWebUrlBuilder';
import { common } from '@kit.AbilityKit';

@Builder
export function ThemeBrowserPageBuilder() {
  ThemeBrowserPage();
}

@ComponentV2
export struct ThemeBrowserPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: ThemeBrowserPageViewModel = new ThemeBrowserPageViewModel();
  @Local private themeList: ThemeRecord[] = [];
  @Local private showMissingSite: boolean = false;

  private toast(message: ResourceStr): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message, duration: 2000 });
    } catch (_e) {
    }
  }

  private async reloadList(): Promise<void> {
    this.themeList = await this.vm.buildThemeListWithSiteThemes();
    this.vm.endRefresh();
  }

  private openThemeWeb(themeId: string | undefined, action: string): void {
    void this.launchWeb(themeId, action);
  }

  private async launchWeb(themeId: string | undefined, action: string): Promise<void> {
    if (!this.vm.site) {
      return;
    }
    const theme = await this.vm.resolveThemeForWeb(themeId, themeId === undefined || themeId === this.vm.currentThemeId);
    if (!theme) {
      this.toast($r('app.string.could_not_load_theme'));
      return;
    }
    const actionType = this.vm.themeWebTypeForAction(action);
    const url = buildThemeWebUrl(this.vm.site, theme, actionType, !theme.free);
    if (!url || url.length === 0) {
      this.toast($r('app.string.could_not_load_theme'));
      return;
    }
    if (actionType === 'PREVIEW' || !theme.wpComTheme) {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      ctx.openLink(url).catch(() => this.toast($r('app.string.could_not_load_theme')));
      return;
    }
    this.pathStack.pushPathByName('ThemeWebPage', {
      siteUrl: this.vm.site.url,
      siteId: this.vm.site.siteId,
      localId: this.vm.site.localId,
      themeId: theme.themeId,
      actionType,
      themeJson: JSON.stringify(theme)
    }, (info: PopInfo) => {
      const result = info.result as Record<string, Object> | undefined;
      const activated = result ? String(result['themeId'] ?? '') : '';
      if (activated.length > 0) {
        void this.vm.activateTheme(activated).then(() => this.reloadList());
      }
    });
  }

  private contentCallbacks(): ThemeBrowserContentCallbacks {
    return {
      onSwipeRefresh: async () => {
        await this.vm.onSwipeRefresh();
        await this.reloadList();
      },
      onThemeDemo: (themeId: string, _isCurrent: boolean) => this.openThemeWeb(themeId, 'demo'),
      onThemeCustomize: (themeId: string | undefined) => this.openThemeWeb(themeId, 'customize'),
      onThemeDetails: (themeId: string | undefined) => this.openThemeWeb(themeId, 'details'),
      onThemeSupport: (themeId: string | undefined) => this.openThemeWeb(themeId, 'support'),
      onThemeActivate: (themeId: string) => {
        void this.vm.activateTheme(themeId).then(() => this.reloadList());
      }
    };
  }

  @Builder
  private successDialog() {
    if (this.vm.successDialog) {
      Column({ space: 12 }) {
        Text(this.successPrompt()).fontSize(16).padding(16)
        Row({ space: 16 }) {
          Button($r('app.string.theme_done')).onClick(() => this.vm.dismissSuccess())
          Button($r('app.string.theme_manage_site')).onClick(() => {
            this.vm.dismissSuccess();
            this.pathStack.pop();
          })
        }
      }.padding(24).backgroundColor($r('app.color.background_default')).borderRadius(8)
    }
  }

  private successPrompt(): string {
    if (!this.vm.successDialog) {
      return '';
    }
    let msg = `${this.vm.successDialog.themeName}`;
    if (this.vm.successDialog.authorName.length > 0) {
      msg = `${msg} — ${this.vm.successDialog.authorName}`;
    }
    return msg;
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.themes')).fontSize(20).layoutWeight(1).margin({ left: 16 })
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        if (this.showMissingSite) {
          Column() {
            Text($r('app.string.blog_not_found')).fontSize(16)
          }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          ThemeBrowserContent({
            themes: this.themeList,
            currentThemeId: this.vm.currentThemeId,
            currentThemeName: this.vm.currentThemeName,
            planId: this.vm.planId,
            refreshing: this.vm.refreshing,
            callbacks: this.contentCallbacks()
          }).layoutWeight(1)
        }
      }.width('100%').height('100%')
      if (this.vm.successDialog) {
        Column() {
          this.successDialog()
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
          .backgroundColor('rgba(0,0,0,0.4)')
          .onClick(() => {})
      }
    }.hideTitleBar(true).backgroundColor($r('app.color.background_default'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        const params = ctx.pathInfo.param as ThemeBrowserPageParams;
        void this.vm.initialize(params).then(async (ok) => {
          if (!ok) {
            this.showMissingSite = true;
            this.toast($r('app.string.blog_not_found'));
            this.pathStack.pop();
            return;
          }
          await this.reloadList();
          if (this.vm.statusMessage) {
            this.toast(this.vm.statusMessage);
            this.vm.clearStatus();
          }
        });
      })
      .onShown(() => {
        void this.vm.onResume().then(() => this.reloadList());
      })
  }
}