import { webview } from '@kit.ArkWeb';
import { common } from '@kit.AbilityKit';
import { AccountSessionStore } from '../persistence/AccountSessionStore';
import { buildAutoPostHtml } from '../plugins/jetpack/WebFormPostHtml';
import { WPWebProgressLayout } from '../pages/components/WPWebViewPage/ProgressLayout';
import { ThemeWebPageViewModel, WPCOM_LOGIN_URL } from './viewmodel/ThemeWebPageViewModel';
import { ThemeWebRouteParams } from './model/ThemeRecord';

@Builder
export function ThemeWebPageBuilder() {
  ThemeWebPage();
}

@ComponentV2
export struct ThemeWebPage {
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  @Local private vm: ThemeWebPageViewModel = new ThemeWebPageViewModel();
  @Local private loadFailed: boolean = false;

  private postLoginForm(loginUrl: string): void {
    const fields: Record<string, string> = {};
    const token = AccountSessionStore.getAccessToken();
    if (token.length > 0) {
      fields['authorization'] = `Bearer ${encodeURIComponent(token)}`;
    }
    const html = buildAutoPostHtml(loginUrl, fields);
    this.controller.loadData(html, 'text/html', 'UTF-8', loginUrl);
    this.vm.loading = true;
  }

  private openExternal(url: string): void {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    ctx.openLink(url).catch(() => {
      this.loadFailed = true;
    });
    this.pathStack.pop();
  }

  private finishActivate(): void {
    this.pathStack.pop({
      themeId: this.vm.activationThemeId()
    });
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
            .onClick(() => this.pathStack.pop())
          Text(this.vm.title).fontSize(18).layoutWeight(1).margin({ left: 8 }).maxLines(1)
          if (this.vm.showActivate) {
            Text($r('app.string.theme_activate_button')).fontSize(16).margin({ right: 16 })
              .onClick(() => this.finishActivate())
          }
        }.width('100%').height(56).padding({ left: 16, right: 8 })
        if (!this.vm.useInAppWeb) {
          Column() {
            Text($r('app.string.could_not_load_theme')).fontSize(16)
          }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.loadFailed || this.vm.failed) {
          Column() {
            Text($r('app.string.could_not_load_theme')).fontSize(16)
          }.layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Stack() {
            Web({ src: this.vm.url, controller: this.controller })
              .javaScriptAccess(true)
              .domStorageAccess(true)
              .width('100%').height('100%')
              .onControllerAttached(() => {
                if (this.vm.authUrl.length > 0 && this.vm.hasAccessToken()) {
                  this.postLoginForm(this.vm.authUrl.length > 0 ? this.vm.authUrl : WPCOM_LOGIN_URL);
                } else if (!this.vm.hasAccessToken()) {
                  this.loadFailed = true;
                }
              })
              .onPageBegin(() => {
                this.vm.loading = true;
              })
              .onPageEnd(() => {
                this.vm.loading = false;
              })
              .onErrorReceive(() => {
                this.vm.failed = true;
              })
            if (this.vm.loading) {
              WPWebProgressLayout()
            }
          }.layoutWeight(1).width('100%')
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.background_default'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        const params = ctx.pathInfo.param as ThemeWebRouteParams;
        void this.vm.start(params).then((ok) => {
          if (!ok) {
            this.getUIContext().getPromptAction().showToast({ message: $r('app.string.could_not_load_theme') });
            this.pathStack.pop();
            return;
          }
          if (!this.vm.useInAppWeb) {
            this.openExternal(this.vm.url);
          }
        });
      })
  }
}