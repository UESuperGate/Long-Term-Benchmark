import { loginShellJetpackStatsParams } from '../navigation/CommonRouteParams';
import { promptAction } from '@kit.ArkUI';
import { JetpackConnectionResultPageViewModel } from './viewmodel/JetpackConnectionResultPageViewModel';
import { AccountSessionStore } from '../persistence/AccountSessionStore';
import { SiteRepository } from '../sites/repository/SiteRepository';
import { SiteRouteParams } from '../sites/repository/SiteRepository';
import { registerJetpackLoginHandler, clearJetpackLoginHandler } from '../plugins/jetpack/LoginShellJetpackContract';

interface ConnectionResultParams extends SiteRouteParams {
  uri?: string;
  signedIn?: boolean;
  fromExternalLink?: boolean;
}

@Builder
export function JetpackConnectionResultPageBuilder() {
  JetpackConnectionResultPage()
}

@ComponentV2
export struct JetpackConnectionResultPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: JetpackConnectionResultPageViewModel = new JetpackConnectionResultPageViewModel();

  private async finishToSource(): Promise<void> {
    if (this.vm.source === 'stats') {
      await SiteRepository.fetchSitesList();
      const siteUrl = this.vm.site?.url ?? '';
      this.pathStack.replacePathByName('StatsPage', { siteUrl, launchedFrom: 'QUICK_ACTIONS', site: this.vm.site });
    } else {
      this.pathStack.pop();
    }
  }

  private trackResult(): void {
  const reason = this.vm.reason;
    if (reason.length > 0) {
      if (reason === 'already-connected') {
        promptAction.showToast({ message: $r('app.string.jetpack_already_connected_toast') });
      } else {
        promptAction.showToast({
          message: `Connection to Jetpack failed: ${reason}`,
          duration: 3000
        });
      }
    }
  }

  private openLogin(): void {
    registerJetpackLoginHandler((success: boolean) => {
      clearJetpackLoginHandler();
      this.vm.signedIn = success && AccountSessionStore.isSignedIn();
      if (this.vm.signedIn) {
        this.trackResult();
      }
      this.finishToSource();
    });
    this.pathStack.pushPathByName('LoginShell', loginShellJetpackStatsParams());
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28).accessibilityText($r('app.string.navigate_back_desc'))
            .accessibilityDescription($r('app.string.navigate_back_desc'))
            .onClick(() => {
              this.finishToSource();
            })
          Text($r('app.string.stats')).fontSize(20).margin({ left: 16 }).layoutWeight(1)
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        Stack() {
          LoadingProgress()
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.background_color'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as ConnectionResultParams;
      AccountSessionStore.hydrate().then(() => {
        this.vm.initialize(params?.uri ?? '', params, params?.signedIn);
        if (!this.vm.hasUri) {
          this.pathStack.pop();
          return;
        }
        if (this.vm.fromExternalLink || params?.fromExternalLink === true) {
          // Deep link visit — analytics hook reserved for orchestrator.
        }
        if (this.vm.signedIn) {
          this.trackResult();
          this.finishToSource();
        } else {
          this.openLogin();
        }
      });
    })
    .onBackPressed(() => {
      this.finishToSource();
      return true;
    })
  }
}