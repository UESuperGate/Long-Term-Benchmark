import { ElementAvatar } from '../Avatar/Avatar'
import { ElementButton } from '../Button/Button'
import { ElementSenderName } from '../SenderName/SenderName'
import { ElementTimelineItemEventContentView, MessageContent } from '../TimelineItemEventContentView/TimelineItemEventContentView'
import { TimelineProtectionState, MatrixUser, UserStatus } from './TimelineItemRowModels'
@ObservedV2
export class MessageEventData extends MessageContent {
  @Trace eventId?: string
  @Trace isMine?: boolean
  @Trace isDm?: boolean
  @Trace grouped?: boolean
  @Trace senderId?: string
  @Trace displayName?: string
  @Trace time?: string
  @Trace reply?: string
  @Trace replyId?: string
  @Trace failed?: boolean
  @Trace shield?: boolean
  @Trace reaction?: string
  @Trace seenBy?: string
}
// Implementation: MessagesPage
// features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/TimelineItemRow.kt
@ComponentV2
export struct ElementTimelineItemRow {
  @Param timelineItem?: Object = undefined
  @Param timelineMode?: Object = undefined
  @Param timelineRoomInfo?: Object = undefined
  @Param isLastOutgoingMessage?: boolean = undefined
  @Param timelineProtectionState?: TimelineProtectionState = undefined
  @Param focusedEventId?: string = undefined
  @Param displayThreadSummaries?: boolean = undefined
  @Event onUserDataClick?: (arg0: MatrixUser) => void
  @Event onLinkClick?: (arg0: Object) => void
  @Event onLinkLongClick?: (arg0: Object) => void
  @Event onContentClick?: (arg0: Object) => void
  @Event onGalleryItemClick?: (arg0: Object, arg1: number) => void
  @Event onLongClick?: (arg0: Object) => void
  @Event inReplyToClick?: (arg0: string) => void
  @Event onReactionClick?: (arg0: string, arg1: Object) => void
  @Event onReactionLongClick?: (arg0: string, arg1: Object) => void
  @Event onMoreReactionsClick?: (arg0: Object) => void
  @Event onReadReceiptClick?: (arg0: Object) => void
  @Event onJoinCallClick?: (arg0: boolean) => void
  @Event onSwipeToReply?: (arg0: Object) => void
  @Event eventSink?: (arg0: Object) => void
  @BuilderParam eventContentView?: () => void

  private item(): MessageEventData {
    return (this.timelineItem as MessageEventData | undefined) ?? new MessageEventData()
  }
  build() {
    Column({ space: 4 }) {
      if (this.item().kind === 'virtual' || this.item().kind === 'state' || this.item().kind === 'group') {
        Text(this.item().body).fontSize(14).fontColor($r('app.color.compound_text_secondary')).textAlign(TextAlign.Center).width('100%')
      } else if (this.item().kind === 'call') {
        ElementButton({ text: $r('app.string.action_join'), uiOnClick: () => this.onJoinCallClick?.(false) })
      } else {
        Row({ space: 4 }) {
          if (!this.item().isMine && !this.item().isDm) {
            ElementAvatar({ avatarData: { id: this.item().senderId ?? '', name: this.item().displayName, size: 32 } })
              .onClick(() => this.onUserDataClick?.({ userId: this.item().senderId ?? '', displayName: this.item().displayName }))
          }
          Column({ space: 4 }) {
            if (!this.item().isMine && !this.item().isDm) {
              ElementSenderName({ senderId: this.item().senderId, senderProfile: this.item() })
            }
            if (this.item().reply) {
              Text(this.item().reply).maxLines(2).fontSize(14).fontColor($r('app.color.compound_text_secondary')).padding(4)
                .backgroundColor($r('app.color.compound_bg_canvas_default')).borderRadius(6)
                .onClick(() => this.inReplyToClick?.(this.item().replyId ?? ''))
            }
            if (this.eventContentView) {
              this.eventContentView()
            } else {
              ElementTimelineItemEventContentView({ eventId: this.item().eventId, content: this.item(),
                onContentClick: () => this.onContentClick?.(this.item()),
                onGalleryItemClick: (index: number) => this.onGalleryItemClick?.(this.item(), index),
                onLinkClick: this.onLinkClick, onLinkLongClick: this.onLinkLongClick, eventSink: this.eventSink,
                onLongClick: () => this.onLongClick?.(this.item()) })
            }
            Row({ space: 4 }) {
              if (this.item().failed || this.item().shield) {
                Image(this.item().failed ? $r('app.media.ic_compound_error_solid') : $r('app.media.ic_compound_shield')).width(16).height(16)
                  .onClick(() => this.eventSink?.(this.item().failed ? 'failed' : 'shield'))
              }
              Text(this.item().time ?? '').fontSize(12).fontColor($r('app.color.compound_text_secondary'))
              if (this.isLastOutgoingMessage && !this.item().failed) {
                Image($r('app.media.ic_compound_check_circle')).width(14).height(14)
              }
            }.alignSelf(ItemAlign.End)
          }.alignItems(HorizontalAlign.Start).padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .constraintSize({ maxWidth: '80%' }).borderRadius(12)
            .backgroundColor(this.item().isMine ? $r('app.color.compound_bg_accent_subtle') : $r('app.color.compound_bg_subtle_secondary'))
            .gesture(GestureGroup(GestureMode.Exclusive,
              PanGesture({ direction: PanDirection.Horizontal, distance: 40 }).onActionStart(() => this.onSwipeToReply?.(this.item())),
              LongPressGesture().onAction(() => this.onLongClick?.(this.item()))))
        }.alignItems(VerticalAlign.Top)
        if (this.item().reaction) {
          Row({ space: 8 }) {
            Text(this.item().reaction).padding(4).fontSize(16)
              .gesture(GestureGroup(GestureMode.Exclusive,
                LongPressGesture().onAction(() => this.onReactionLongClick?.(this.item().reaction ?? '', this.item())),
                TapGesture().onAction(() => this.onReactionClick?.(this.item().reaction ?? '', this.item()))))
            Image($r('app.media.ic_compound_reaction_add')).width(20).height(20).onClick(() => this.onMoreReactionsClick?.(this.item()))
          }.backgroundColor($r('app.color.compound_bg_subtle_secondary')).borderRadius(10).padding(4)
        }
        if (this.item().seenBy) {
          ElementAvatar({ avatarData: { id: this.item().seenBy ?? '', size: 16 } })
            .onClick(() => this.onReadReceiptClick?.(this.item()))
        }
      }
    }.width('100%').padding({ left: 16, right: 16, top: this.item().grouped ? 2 : 16 })
      .alignItems(this.item().isMine ? HorizontalAlign.End : HorizontalAlign.Start)
      .backgroundColor(this.focusedEventId && this.focusedEventId === this.item().eventId ? $r('app.color.compound_border_accent_subtle') : Color.Transparent)
  }
}
