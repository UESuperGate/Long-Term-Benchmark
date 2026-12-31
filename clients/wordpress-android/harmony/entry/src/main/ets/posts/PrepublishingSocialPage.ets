import { PrepublishingToolbar } from './components/PrepublishingAddCategoryPage/PrepublishingToolbar';
import { PrepublishingSocialScreen } from './components/PrepublishingSocialPage/PrepublishingSocialScreen';
import {
  EditShareMessageParams,
  EditShareMessageResult
} from './model/PrepublishingSocialPage/PrepublishingSocialModels';
import { PrepublishingSocialPageViewModel } from './viewmodel/PrepublishingSocialPageViewModel';

@Builder
export function PrepublishingSocialPageBuilder() {
  PrepublishingSocialPage()
}

// PrepublishingSocialFragment.kt, prepublishing_social_fragment.xml, PrepublishingSocialScreen.kt
@ComponentV2
export struct PrepublishingSocialPage {
  @Local private vm: PrepublishingSocialPageViewModel = new PrepublishingSocialPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private wireViewModel(): void {
    this.vm.onNavigateBack = () => {
      this.pathStack.pop();
    };
    this.vm.onOpenEditShareMessage = (params: EditShareMessageParams) => {
      this.pathStack.pushPathByName('EditJetpackSocialShareMessagePage', params,
        (popInfo: PopInfo) => {
          this.vm.applyShareMessageResult(popInfo.result as EditShareMessageResult | undefined);
        });
    };
    this.vm.onOpenSubscribeJetpackSocial = () => {
      // UNWIRED: EditorJetpackSocialViewModel.onJetpackSocialSubscribeClick — needs in-app browser / checkout WebView
    };
  }

  build() {
    NavDestination() {
      Column() {
        PrepublishingToolbar({
          toolbarTitle: $r('app.string.prepublishing_nudges_toolbar_title_social'),
          onBack: () => this.vm.onBackButtonClick()
        })

        if (this.vm.uiPhase === 'loaded') {
          PrepublishingSocialScreen({
            connections: this.vm.connections,
            shareMessage: this.vm.shareMessage,
            isShareMessageEnabled: this.vm.isShareMessageEnabled,
            showShareLimitUi: this.vm.showShareLimitUi,
            shareLimitDescription: this.vm.shareLimitDescription,
            isLowOnShares: this.vm.isLowOnShares,
            subscribeButtonLabel: this.vm.subscribeButtonLabel(),
            onShareMessageClick: () => this.vm.onShareMessageRowClick(),
            onConnectionSharingChange: (connectionId: number, enabled: boolean) => {
              this.vm.onConnectionSharingChange(connectionId, enabled);
            },
            onSubscribeClick: () => this.vm.onSubscribeButtonClick()
          })
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.wireViewModel();
      this.vm.start();
    })
    .onShown(() => this.vm.onPageShown())
    .onBackPressed(() => {
      this.vm.onBackButtonClick();
      return true;
    })
  }
}