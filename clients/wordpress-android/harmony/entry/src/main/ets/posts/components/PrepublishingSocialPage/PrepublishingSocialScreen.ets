import { PostSocialConnectionModel } from '../../model/PrepublishingSocialPage/PrepublishingSocialModels';
import { JetpackSocialConnectionsContainer } from './JetpackSocialConnectionsContainer';
import { JetpackSocialSubscribeButton } from './JetpackSocialSubscribeButton';
import { PrepublishingSocialDivider } from './PrepublishingSocialDivider';
import { SocialShareLimitDescription } from './SocialShareLimitDescription';

// PrepublishingSocialScreen.kt
@ComponentV2
export struct PrepublishingSocialScreen {
  @Param connections: PostSocialConnectionModel[] = [];
  @Param shareMessage: string = '';
  @Param isShareMessageEnabled: boolean = true;
  @Param showShareLimitUi: boolean = false;
  @Param shareLimitDescription: string = '';
  @Param isLowOnShares: boolean = false;
  @Param subscribeButtonLabel: ResourceStr = '';
  @Event onShareMessageClick: () => void = () => {};
  @Event onConnectionSharingChange: (connectionId: number, enabled: boolean) => void =
    (_connectionId: number, _enabled: boolean) => {};
  @Event onSubscribeClick: () => void = () => {};

  build() {
    Column() {
      PrepublishingSocialDivider()

      JetpackSocialConnectionsContainer({
        connections: this.connections,
        shareMessage: this.shareMessage,
        isShareMessageEnabled: this.isShareMessageEnabled,
        onShareMessageClick: () => this.onShareMessageClick(),
        onConnectionSharingChange: (connectionId: number, enabled: boolean) => {
          this.onConnectionSharingChange(connectionId, enabled);
        }
      })

      if (this.showShareLimitUi) {
        SocialShareLimitDescription({
          descriptionText: this.shareLimitDescription,
          isLowOnShares: this.isLowOnShares
        })

        JetpackSocialSubscribeButton({
          buttonLabel: this.subscribeButtonLabel,
          onButtonClick: () => this.onSubscribeClick()
        })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
  }
}