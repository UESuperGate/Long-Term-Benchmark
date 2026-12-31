import { loginShellJetpackStatsParams } from '../navigation/CommonRouteParams';
import { webview } from '@kit.ArkWeb';
import { JetpackConnectionWebViewPageViewModel } from './viewmodel/JetpackConnectionWebViewPageViewModel';
import { WPWebProgressLayout } from './components/WPWebViewPage/ProgressLayout';
import { AccountSessionStore } from '../persistence/AccountSessionStore';
import { SiteRouteParams } from '../sites/repository/SiteRepository';
import { buildAutoPostHtml } from '../plugins/jetpack/WebFormPostHtml';
import {
  clearJetpackLoginHandler,
  registerJetpackLoginHandler
} from '../plugins/jetpack/LoginShellJetpackContract';

interface JetpackConnectionParams extends SiteRouteParams {
  url_to_load?: string;
  tracking_source?: string;
  action_bar_title?: string;
  USE_GLOBAL_WPCOM_USER?: boolean;
  redirectPage?: string;
}

@Builder
export function JetpackConnectionWebViewPageBuilder() {
  JetpackConnectionWebViewPage()
}

@ComponentV2
export struct JetpackConnectionWebViewPage {
  private pathStack: NavPathStack = new NavPathStack();
  private controller: webview.WebviewController = new webview.WebviewController();
  @Local private vm: JetpackConnectionWebViewPageViewModel = new JetpackConnectionWebViewPageViewModel();

  private navigateBack(): void {
    if (this.vm.url.length > 0 && !this.vm.authRequired && this.controller.accessBackward()) {
      this.controller.backward();
    } else {
      this.pathStack.pop();
    }
  }

  private postLoginForm(loginUrl: string, fields: Record<string, string>): void {
    const token = AccountSessionStore.getAccessToken();
    if (token.length > 0) {
      fields['authorization'] = `Bearer ${encodeURIComponent(token)}`;
    }
    const html = buildAutoPostHtml(loginUrl, fields);
    this.controller.loadData(html, 'text/html', 'UTF-8', loginUrl);
    this.vm.authRequired = false;
    this.vm.loading = true;
  }

  private restartAfterLogin(): void {
    const redirect = this.vm.redirect;
    const siteParams: SiteRouteParams = {
      siteUrl: this.vm.site?.url,
      siteId: this.vm.site?.siteId,
      localId: this.vm.site?.localId,
      username: this.vm.site?.username,
      password: this.vm.site?.password
    };
    this.pathStack.replacePathByName('JetpackConnectionWebViewPage', {
      url_to_load: redirect.length > 0 ? redirect : this.vm.url,
      tracking_source: this.vm.source,
      siteUrl: siteParams.siteUrl,
      siteId: siteParams.siteId,
      localId: siteParams.localId,
      username: siteParams.username,
      password: siteParams.password,
      USE_GLOBAL_WPCOM_USER: true
    });
  }

  private intercept(url: string): boolean {
    const host = this.vm.host(url);
    const siteHost = this.vm.host(this.vm.site?.url ?? '');
    const pathMatch = url.match(/^https?:\/\/[^\/?#]+([^?#]*)/i);
    const path = pathMatch ? pathMatch[1] : '';
    if (/^wordpress:\/\/jetpack-connection(?:[/?#]|$)/i.test(url)) {
      this.pathStack.replacePathByName('JetpackConnectionResultPage', {
        uri: url,
        siteUrl: this.vm.site?.url,
        siteId: this.vm.site?.siteId,
        localId: this.vm.site?.localId,
        username: this.vm.site?.username,
        password: this.vm.site?.password,
        isJetpackInstalled: this.vm.site?.isJetpackInstalled,
        isJetpackConnected: this.vm.site?.isJetpackConnected
      });
      return true;
    }
    if (siteHost.length > 0 && host === siteHost && path.includes('/wp-login.php') && url.includes('redirect_to=')) {
      const redirectTo = this.vm.extractRedirect(url);
      this.vm.redirect = redirectTo;
      const loginUrl = this.vm.site?.loginUrl ?? url.split('?')[0];
      this.postLoginForm(loginUrl, this.vm.siteCredentialPostFields(redirectTo));
      return true;
    }
    if (siteHost.length > 0 && host === siteHost && path.includes('/wp-admin/admin.php') && this.vm.redirect.length > 0) {
      const destination = this.vm.redirect;
      this.vm.redirect = '';
      this.controller.loadUrl(destination);
      return true;
    }
    if (host === 'wordpress.com' && (path === '/log-in' || path === '/log-in/jetpack') && url.includes('redirect_to=')) {
      this.vm.redirect = this.vm.extractRedirect(url);
      registerJetpackLoginHandler((success: boolean) => {
        clearJetpackLoginHandler();
        if (success && AccountSessionStore.isSignedIn()) {
          this.restartAfterLogin();
        } else {
          this.pathStack.pop();
        }
      });
      this.pathStack.pushPathByName('LoginShell', loginShellJetpackStatsParams());
      return true;
    }
    return false;
  }

  private async loadInitial(): Promise<void> {
    if (this.vm.url.length === 0) {
      this.pathStack.pop();
      return;
    }
    if (this.vm.useGlobalUser) {
      const redirectTo = this.vm.url;
      const fields = await this.vm.wpComLoginPostFields(redirectTo);
      this.postLoginForm('https://wordpress.com/wp-login.php', fields);
    } else {
      this.vm.authRequired = false;
      this.controller.loadUrl(this.vm.url);
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28)
            .accessibilityText($r('app.string.navigate_back_desc'))
            .accessibilityDescription($r('app.string.navigate_back_desc'))
            .onClick(() => {
              this.pathStack.pop();
            })
          Column() {
            if (this.vm.title.length > 0) {
              Text(this.vm.title).fontSize(20).maxLines(1)
            }
            if ((this.vm.site?.url ?? '').length > 0) {
              Text(this.vm.host(this.vm.site?.url ?? '')).fontSize(14).maxLines(1)
            }
          }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 16 })
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.vm.url.length > 0 && !this.vm.authRequired) {
            Web({ src: this.vm.url, controller: this.controller })
              .javaScriptAccess(true)
              .domStorageAccess(true)
              .width('100%')
              .height('100%')
              .onOverrideUrlLoading((request: WebResourceRequest) => this.intercept(request.getRequestUrl()))
              .onPageBegin(() => {
                this.vm.started();
              })
              .onPageEnd(() => {
                this.vm.finished();
              })
              .onErrorReceive(() => {
                this.vm.error(true);
              })
          }
          if (this.vm.loading) {
            WPWebProgressLayout()
          }
          if (this.vm.failed) {
            Column() {
              Text($r('app.string.error_browser_no_network'))
              Text($r('app.string.error_network_connection'))
              Button($r('app.string.retry')).onClick(() => {
                this.vm.started();
                this.controller.refresh();
              })
            }.width('100%').height('100%').justifyContent(FlexAlign.Center)
          }
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('app.color.background_color'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        const params = ctx.pathInfo.param as JetpackConnectionParams;
        AccountSessionStore.hydrate().then(() => {
          if (params) {
            this.vm.initialize(
              params.url_to_load ?? '',
              params,
              params.tracking_source ?? '',
              params.action_bar_title ?? '',
              params.USE_GLOBAL_WPCOM_USER ?? false
            );
            if (params.redirectPage !== undefined) {
              this.vm.redirect = params.redirectPage;
            }
          }
          this.loadInitial();
        });
      })
      .onBackPressed(() => {
        this.navigateBack();
        return true;
      })
  }
}