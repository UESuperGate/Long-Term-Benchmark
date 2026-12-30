import { ElementAvatar } from '../../../components/Avatar/Avatar'
import { ElementSenderName, SenderProfile } from '../../../components/SenderName/SenderName'
import { tintFilter } from '../../../components/IconTint'
import { MessageActionItem, MessageActionTarget } from '../../model/MessageActionsDialog/MessageActionTarget'

@ComponentV2
export struct MessageActionsDialog {
  @Param target?: MessageActionTarget = undefined
  @Event onDismiss?: () => void
  @Event onSelectAction?: (actionId: string, eventOrTransactionId: string) => void
  @Event onEmojiReactionClick?: (emoji: string, eventOrTransactionId: string) => void
  @Event onCustomReactionClick?: (eventOrTransactionId: string) => void
  @Event onVerifiedUserSendFailureClick?: (eventOrTransactionId: string) => void

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private selectAction(item: MessageActionItem): void {
    const id = this.target?.eventOrTransactionId ?? ''
    this.onDismiss?.()
    this.onSelectAction?.(item.id, id)
  }
  private react(emoji: string): void {
    const id = this.target?.eventOrTransactionId ?? ''
    this.onDismiss?.()
    this.onEmojiReactionClick?.(emoji, id)
  }
  @Builder
  private summary() {
    Row({ space: 8 }) {
      ElementAvatar({ avatarData: { id: this.target?.senderId ?? '', name: this.target?.senderName,
        url: this.target?.senderAvatarUrl, size: 32 } })
      Column({ space: 2 }) {
        Row({ space: 16 }) {
          Row() {
            ElementSenderName({ senderId: this.target?.senderId,
              senderProfile: { displayName: this.target?.senderName } as SenderProfile, senderNameMode: 'ActionList' })
          }.layoutWeight(1)
          Text(this.target?.sentTimeFull ?? '').fontSize(12)
            .fontColor($r('app.color.compound_text_secondary'))
        }.width('100%')
        Text(this.target?.body ?? '').fontSize(14).fontColor($r('app.color.compound_text_secondary'))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').padding({ left: 16, right: 16 })
  }
  @Builder
  private reactions() {
    Row() {
      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.target?.recentEmojis ?? [], (emoji: string) => {
            Button(emoji).width(48).height(48)
              .backgroundColor(this.target?.highlightedEmojis.includes(emoji) ?
                $r('app.color.compound_bg_action_primary_rest') : $r('app.color.compound_bg_subtle_secondary'))
              .onClick(() => this.react(emoji))
          }, (emoji: string) => emoji + ':' + this.target?.highlightedEmojis.includes(emoji))
        }.padding({ left: 16, right: 16 })
      }.scrollable(ScrollDirection.Horizontal).layoutWeight(1).align(Alignment.TopStart)
      Button({ type: ButtonType.Normal }) {
        Image($r('app.media.ic_compound_reaction_add')).width(24).height(24).supportSvg2(true)
      }.width(48).height(48).backgroundColor(Color.Transparent)
        .accessibilityDescription(this.str($r('app.string.a11y_react_with_other_emojis')))
        .margin({ right: 10 }).onClick(() => {
          const id = this.target?.eventOrTransactionId ?? ''
          this.onDismiss?.()
          this.onCustomReactionClick?.(id)
        })
    }.width('100%').padding({ top: 16, bottom: 16 })
  }
  @Builder
  private actionRow(item: MessageActionItem) {
    Row({ space: 16 }) {
      Image(item.icon).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(item.destructive ?
          $r('app.color.compound_icon_critical_primary') : $r('app.color.compound_icon_primary')))
      Text(item.title).fontSize(16).fontColor(item.destructive ?
        $r('app.color.compound_text_critical_primary') : $r('app.color.compound_text_primary'))
    }.width('100%').padding({ left: 24, right: 24, top: 16, bottom: 16 })
      .onClick(() => this.selectAction(item))
  }
  build() {
    if (this.target) {
      Stack({ alignContent: Alignment.Bottom }) {
        Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
          .onClick(() => this.onDismiss?.())
        // HIT-TEST: blocks-input: the message action sheet blocks taps on the timeline underneath.
        Column() {
          Scroll() {
            Column() {
              this.summary()
              if (this.target?.messageShield) {
                Text(this.target.messageShield).fontSize(14)
                  .fontColor($r('app.color.compound_text_secondary'))
                  .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              } else { Blank().height(14) }
              Divider().width('100%')
              if (this.target?.verifiedUserSendFailure) {
                Text(this.target.verifiedUserSendFailure).fontSize(14)
                  .fontColor($r('app.color.compound_text_critical_primary'))
                  .padding(16).onClick(() => {
                    const id = this.target?.eventOrTransactionId ?? ''
                    this.onDismiss?.()
                    this.onVerifiedUserSendFailureClick?.(id)
                  })
                Divider().width('100%')
              }
              if (this.target?.displayEmojiReactions) {
                this.reactions()
                Divider().width('100%')
              }
              ForEach(this.target?.actions ?? [], (item: MessageActionItem) => {
                this.actionRow(item)
              }, (item: MessageActionItem) => [item.id, String(item.title.id), String(item.icon.id),
                String(item.destructive)].join(':'))
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.width('100%').height('90%').align(Alignment.TopStart)
        }.width('100%').backgroundColor($r('app.color.compound_bg_canvas_default'))
      }.width('100%').height('100%')
    }
  }
}
