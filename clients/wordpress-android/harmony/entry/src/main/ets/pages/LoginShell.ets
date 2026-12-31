import { LoginPrologueRevampedPage } from '../accounts/LoginPrologueRevampedPage';
import { LoginSiteApplicationPasswordPage } from '../accounts/LoginSiteApplicationPasswordPage';
import { ShareIntentReceiverPage2 } from './ShareIntentReceiverPage2';
import { AccountSessionStore } from '../persistence/AccountSessionStore';
import { completeJetpackLogin, isJetpackStatsLoginRequest } from '../plugins/jetpack/LoginShellJetpackContract';
import { LoginSiteApplicationPasswordPageViewModel } from '../accounts/viewmodel/LoginSiteApplicationPasswordPageViewModel';
import { ApplicationPasswordResultBus } from '../accounts/service/ApplicationPasswordResultBus';
import { wpComLoginService } from '../accounts/service/WpComLoginService';
import { common } from '@kit.AbilityKit';

let loginShellSwitch: ((name: string) => void) | undefined;
export function switchLoginShell(name: string): void { loginShellSwitch?.(name); }

@Builder
export function LoginShellBuilder() {
  LoginShell()
}

@ComponentV2
export struct LoginShell {
  @Local active: string = 'LoginPrologueRevampedPage';
  @Local discoveryLoading: boolean = false;
  @Local discoveryError: string = '';
  @Local oauthLoading: boolean = false;
  @Local oauthError: boolean = false;
  @Local private siteVm: LoginSiteApplicationPasswordPageViewModel = new LoginSiteApplicationPasswordPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();
  private jetpackStatsFlow: boolean = false;

  aboutToAppear(): void {
    loginShellSwitch = (next: string) => this.switchTo(next);
  }

  aboutToDisappear(): void {
    loginShellSwitch = undefined;
  }

  private switchTo(next: string): void {
    if (['LoginPrologueRevampedPage', 'LoginSiteApplicationPasswordPage', 'ShareIntentReceiverPage2'].includes(next)) {
      this.active = next;
    } else {
      this.pathStack.pushPathByName(next, null);
    }
  }

  private async openLink(url: string): Promise<void> {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      await ctx.openLink(url);
    } catch (_e) {
      this.oauthError = true;
    }
  }

  private async startWpComLogin(): Promise<void> {
    this.oauthLoading = true;
    this.oauthError = false;
    await wpComLoginService.savePendingFlow('PROLOGUE');
    const url = await wpComLoginService.buildAuthorizeUrl();
    await this.openLink(url);
    this.oauthLoading = false;
  }

  private async runDiscovery(address: string): Promise<void> {
    this.siteVm.siteAddress = address;
    this.discoveryLoading = true;
    this.discoveryError = '';
    const outcome = await this.siteVm.continueLogin();
    this.discoveryLoading = false;
    if (outcome === 'oauth') {
      await this.startWpComLogin();
      return;
    }
    if (outcome === 'app_password') {
      const url = ApplicationPasswordResultBus.consumeAuthorizationUrl();
      if (url.length > 0) { await this.openLink(url); }
      return;
    }
    if (outcome === 'error') {
      this.discoveryError = this.siteVm.error;
    }
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          if (this.active === 'LoginPrologueRevampedPage') {
            LoginPrologueRevampedPage({
              onNavigate: (next: string) => this.switchTo(next),
              onWpComLogin: () => { void this.startWpComLogin(); }
            })
          } else if (this.active === 'LoginSiteApplicationPasswordPage') {
            LoginSiteApplicationPasswordPage({
              onNavigate: (next: string) => this.switchTo(next),
              isLoading: this.discoveryLoading,
              errorMessage: this.discoveryError,
              onDiscover: (address: string) => { void this.runDiscovery(address); },
              onCancelDiscovery: () => { this.discoveryLoading = false; },
              onClearError: () => { this.discoveryError = ''; }
            })
          } else if (this.active === 'ShareIntentReceiverPage2') {
            ShareIntentReceiverPage2({ onNavigate: (next: string) => this.switchTo(next) })
          }
        }
        .layoutWeight(1)
        .width('100%')

        if (this.oauthLoading || this.oauthError) {
          Column({ space: 12 }) {
            if (this.oauthLoading) {
              LoadingProgress().width(40).height(40)
              Text($r('app.string.logging_in'))
            }
            if (this.oauthError) {
              Text($r('app.string.login_error_generic'))
              Button($r('app.string.login_error_button')).onClick(() => { this.oauthError = false; })
            }
          }
          .padding(24)
          .backgroundColor($r('app.color.white'))
          .borderRadius(12)
        }
      }
      .width('100%')
      .height('100%')
    }
    .onBackPressed(() => {
      if (this.jetpackStatsFlow) {
        completeJetpackLogin(false);
      }
      this.pathStack.pop();
      return true;
    })
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const param = ctx.pathInfo.param as string | Record<string, string> | null | undefined;
      const loginParam: Object | string | undefined =
        param === null || param === undefined ? undefined : param as Object | string;
      this.jetpackStatsFlow = isJetpackStatsLoginRequest(loginParam);
      if (typeof param === 'string' && param.length > 0) {
        this.switchTo(param);
      } else if (param !== undefined && param !== null && typeof param === 'object') {
        const requested = param['requested'];
        if (requested !== undefined) {
          this.switchTo(requested);
        }
      }
    })
    .onHidden(() => {
      if (this.jetpackStatsFlow) {
        const success = AccountSessionStore.isSignedIn();
        completeJetpackLogin(success);
        this.jetpackStatsFlow = false;
      }
    })
    .hideTitleBar(true)
    .backgroundColor($r('app.color.login_prologue_revamped_background'))
  }
}