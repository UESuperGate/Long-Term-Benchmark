import { PostSocialConnectionModel } from '../../model/PrepublishingSocialPage/PrepublishingSocialModels';
import { PostSocialConnectionRow } from './PostSocialConnectionRow';
import { PostSocialMessageRow } from './PostSocialMessageRow';
import { PrepublishingSocialDivider } from './PrepublishingSocialDivider';

// EditPostJetpackSocialConnectionsContainer.kt — private until NewStatsPage lands shared component
@ComponentV2
export struct JetpackSocialConnectionsContainer {
  @Param connections: PostSocialConnectionModel[] = [];
  @Param shareMessage: string = '';
  @Param isShareMessageEnabled: boolean = true;
  @Event onShareMessageClick: () => void = () => {};
  @Event onConnectionSharingChange: (connectionId: number, enabled: boolean) => void =
    (_connectionId: number, _enabled: boolean) => {};

  build() {
    Column() {
      ForEach(this.connections, (connection: PostSocialConnectionModel) => {
        Column() {
          PostSocialConnectionRow({
            connection: connection,
            onSharingChange: (enabled: boolean) => {
              this.onConnectionSharingChange(connection.connectionId, enabled);
            }
          })
          PrepublishingSocialDivider()
        }
      }, (connection: PostSocialConnectionModel) => `${connection.connectionId}_${connection.isSharingEnabled}`)

      PostSocialMessageRow({
        shareMessageText: this.shareMessage,
        rowEnabled: this.isShareMessageEnabled,
        onRowClick: () => this.onShareMessageClick()
      })

      PrepublishingSocialDivider()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}