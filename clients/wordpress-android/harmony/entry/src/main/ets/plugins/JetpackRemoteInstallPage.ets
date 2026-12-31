import { JetpackPluginInstallScreen } from './components/JetpackRemoteInstallPage/JetpackPluginInstallScreen';
import { JetpackRemoteInstallPageViewModel, JetpackRemoteInstallParams } from './viewmodel/JetpackRemoteInstallPageViewModel';
import {
  HelpPageRouteParams,
  JetpackConnectionWebViewRouteParams,
  loginShellJetpackStatsParams
} from '../navigation/CommonRouteParams';
import { SiteRouteParams } from '../sites/repository/SiteRepository';
import { AccountSessionStore } from '../persistence/AccountSessionStore';
import {
  clearJetpackLoginHandler,
  registerJetpackLoginHandler
} from './jetpack/LoginShellJetpackContract';

@Builder
export function JetpackRemoteInstallPageBuilder() {
  JetpackRemoteInstallPage()
}

@ComponentV2
export struct JetpackRemoteInstallPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: JetpackRemoteInstallPageViewModel = new JetpackRemoteInstallPageViewModel();

  private siteRouteParams(): SiteRouteParams {
    return {
      siteUrl: this.vm.siteUrl,
      siteId: undefined,
      username: undefined,
      password: undefined
    };
  }

  private continueConnection(): void {
    if (this.vm.hasAccessToken) {
      const webParams: JetpackConnectionWebViewRouteParams = {
        siteUrl: this.vm.siteUrl,
        tracking_source: this.vm.source,
        USE_GLOBAL_WPCOM_USER: true
      };
      this.pathStack.replacePathByName('JetpackConnectionWebViewPage', webParams);
    } else {
      registerJetpackLoginHandler((success: boolean) => {
        clearJetpackLoginHandler();
        if (success && AccountSessionStore.isSignedIn()) {
          this.vm.hasAccessToken = true;
          this.continueConnection();
        }
      });
      this.pathStack.pushPathByName('LoginShell', loginShellJetpackStatsParams());
    }
  }

  build() {
    NavDestination() {
      JetpackPluginInstallScreen({
        state: this.vm.state,
        onClose: () => {
          this.pathStack.pop();
        },
        onInstall: () => {
          this.vm.startInstall();
        },
        onRetry: () => {
          if (this.vm.manualInstallRequired) {
            this.pathStack.replacePathByName('JetpackFullPluginInstallPage', this.siteRouteParams());
          } else {
            this.vm.startInstall();
          }
        },
        onDone: () => {
          this.continueConnection();
        },
        onSupport: () => {
          const helpParams: HelpPageRouteParams = {
            origin: 'JETPACK_REMOTE_INSTALL_PLUGIN_ERROR',
            siteUrl: this.vm.siteUrl
          };
          this.pathStack.pushPathByName('HelpPage', helpParams);
        }
      })
    }.hideTitleBar(true).backgroundColor($r('app.color.background_default'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        const params = ctx.pathInfo.param as JetpackRemoteInstallParams;
        if (params) {
          this.vm.initialize(params);
        }
      }).onBackPressed(() => {
        if (this.vm.state === 'installing' || this.vm.state === 'done') {
          return true;
        }
        return false;
      })
  }
}