import { BlockedRecipient } from '../../model/BlockedUsersPage2/BlockedRecipient'

@ComponentV2
export struct BlockedUserRow {
  @Param recipient: BlockedRecipient = {
    id: '',
    displayName: '',
    username: '',
    blockedAtLabel: ''
  }
  @Param onRowClick: (recipient: BlockedRecipient) => void = () => {}

  build() {
    Row() {
      // TODO(data-layer): AvatarImageView for recipient avatar
      Column()
        .width(48)
        .height(48)
        .borderRadius(24)
        .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
        .margin({ left: 16 })

      Column() {
        Text(this.recipient.displayName)
          .fontSize(16)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.recipient.username.length > 0) {
          Text(this.recipient.username)
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .margin({ top: 2 })
        }
        if (this.recipient.blockedAtLabel.length > 0) {
          Text(this.recipient.blockedAtLabel)
            .fontSize(14)
            .fontColor($r('app.color.signal_text_secondary'))
            .margin({ top: 2 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 8 })
      .layoutWeight(1)
    }
    .width('100%')
    .constraintSize({ minHeight: 72 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => this.onRowClick(this.recipient))
  }
}