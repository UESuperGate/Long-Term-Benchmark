import { HelpPageRouteParams } from '../navigation/CommonRouteParams';
import { JetpackPluginInstallScreen } from './components/JetpackRemoteInstallPage/JetpackPluginInstallScreen';
import { JetpackFullPluginInstallPageViewModel, JetpackFullPluginInstallParams } from './viewmodel/JetpackFullPluginInstallPageViewModel';

@Builder
export function JetpackFullPluginInstallPageBuilder() {
  JetpackFullPluginInstallPage()
}

@ComponentV2
export struct JetpackFullPluginInstallPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: JetpackFullPluginInstallPageViewModel = new JetpackFullPluginInstallPageViewModel();

  private dismiss(): void {
    this.pathStack.clear();
  }

  build() {
    NavDestination() {
      JetpackPluginInstallScreen({
        state: this.vm.state,
        doneDescription: $r('app.string.jetpack_plugin_install_full_plugin_done_description'),
        doneButton: $r('app.string.jetpack_plugin_install_full_plugin_done_button'),
        onClose: () => this.dismiss(),
        onInstall: () => {
          this.vm.install();
        },
        onDone: () => this.dismiss(),
        onRetry: () => {
          this.vm.install();
        },
        onSupport: () => {
          const helpParams: HelpPageRouteParams = {
            origin: 'JETPACK_INSTALL_FULL_PLUGIN_ERROR',
            siteUrl: this.vm.siteUrl
          };
          this.pathStack.pushPathByName('HelpPage', helpParams);
        }
      })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.background_default'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as JetpackFullPluginInstallParams;
      if (params) {
        this.vm.initialize(params);
      }
    })
    .onBackPressed(() => {
      if (this.vm.state === 'installing' || this.vm.state === 'done') {
        return true;
      }
      this.dismiss();
      return true;
    })
  }
}