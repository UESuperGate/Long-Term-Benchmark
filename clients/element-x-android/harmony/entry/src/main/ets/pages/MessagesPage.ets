import { RouteArgs } from './model/RouteArgs'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { MessageEventData } from '../components/TimelineItemRow/TimelineItemRow'
import { RoomTimeline } from './model/MessagesPage/RoomTimeline'
import { MessagesPageViewModel } from './viewmodel/MessagesPageViewModel'
import { ElementTimelineItemRow } from '../components/TimelineItemRow/TimelineItemRow'
import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTextComposer } from '../components/TextComposer/TextComposer'
import { ElementListItem } from '../components/ListItem/ListItem'
import { ElementTextFieldDialog } from '../components/TextFieldDialog/TextFieldDialog'
import { ElementComposerAlertMolecule } from '../components/ComposerAlertMolecule/ComposerAlertMolecule'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementMatrixUserRow } from '../components/MatrixUserRow/MatrixUserRow'
import { ElementReactionSummaryView, Summary } from '../components/ReactionSummaryView/ReactionSummaryView'
import { ConfirmationDialog2 } from './components/ConfirmationDialog2/ConfirmationDialog2'
import { ElementEndPollConfirmationDialog } from './components/ConfirmationDialog3/ConfirmationDialog3'
import { CustomReactionBottomSheet } from './components/CustomReactionBottomSheet/CustomReactionBottomSheet'
import { MessageActionsDialog } from './components/MessageActionsDialog/MessageActionsDialog'
import { MessageActionTarget } from './model/MessageActionsDialog/MessageActionTarget'
import { ElementAsyncActionErrorDialog } from './components/ErrorDialog8/ErrorDialog8'
import { ElementAlertDialog } from './components/AlertDialog/AlertDialog'
import { ElementModalBottomSheetContent } from './components/ModalBottomSheet/ModalBottomSheet'

@Builder
export function MessagesPageBuilder() {
  MessagesPage()
}

@ComponentV2
export struct MessagesPage {
  private pathStack: NavPathStack = new NavPathStack()
  private timeline: Scroller = new Scroller()
  @Local vm: MessagesPageViewModel = new MessagesPageViewModel()
  @Local sheet: string = ''
  @Local visible: boolean = false
  @Local formatting: boolean = false
  @Local bottomJump: boolean = false
  @Local showMark: boolean = false
  @Local skinOptions: string[] = []
  @Local skinVisible: boolean = false
  @Local overlayName: string = ''
  private text(resource: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(resource.id) ?? ''
  }

  private openSheet(name: string): void {
    this.sheet = name
    this.visible = true
  }

  private focus(id: string): void {
    const index = this.vm.items.findIndex((item: MessageEventData) => item.eventId === id)
    if (index < 0) { this.vm.dialog = 'missing'; return }
    this.vm.focused = id
    this.timeline.scrollToIndex(index, true, ScrollAlign.CENTER)
  }

  private event(item: MessageEventData, action: string): void {
    this.vm.selected = item
    if (action === 'skin') {
      this.skinVisible = this.skinOptions.length > 0
    } else if (action === 'forward') {
      this.pathStack.pushPathByName('ForwardPage', { eventId: item.eventId, roomId: this.vm.room.roomId, fromPinnedEvents: false } as RouteArgs)
    } else if (action === 'editPoll') {
      this.pathStack.pushPathByName('CreatePollPage', { eventId: item.eventId, roomId: this.vm.room.roomId } as RouteArgs)
    } else if (action === 'endPoll') {
      // OVERLAY: ConfirmationDialog3
      this.overlayName = 'ConfirmationDialog3'
    } else if (action === 'actions') {
      // OVERLAY: MessageActionsDialog
      this.overlayName = 'MessageActionsDialog'
    } else if (action === 'more') {
      // OVERLAY: CustomReactionBottomSheet
      this.overlayName = 'CustomReactionBottomSheet'
    } else if (action === 'link') {
      // OVERLAY: ConfirmationDialog2
      this.overlayName = 'ConfirmationDialog2'
    } else if (action === 'reply') {
      this.vm.reply = item
    } else if (action === 'remove' || action === 'shield' || action === 'failed') {
      if (action === 'shield') {
        // OVERLAY: AlertDialog
        this.overlayName = 'AlertDialog'
      } else { this.vm.dialog = action }
    }
  }

  private attachment(source: string): void {
    this.visible = false
    if (source === 'format') {
      this.formatting = true
    } else if (source === 'poll') {
      this.pathStack.pushPathByName('CreatePollPage', { roomId: this.vm.room.roomId } as RouteArgs)
    } else if (source === 'location') {
      if (this.vm.room.mapsSupported === false) { this.vm.dialog = 'maps' }
      else { this.pathStack.pushPathByName('ShareLocationPage', { roomId: this.vm.room.roomId } as RouteArgs) }
    } else {
      // TODO(data-layer) Supply picker results from camera, photo library or file manager.
      this.pathStack.pushPathByName('AttachmentsPreviewPage', { roomId: this.vm.room.roomId, source: source } as RouteArgs)
    }
  }

  @Builder
  sourceItem(icon: Resource, label: Resource, source: string) {
    ElementListItem({ leadingContent: icon, uiOnClick: () => this.attachment(source) }) {
      Text(label).fontSize(16).fontColor($r('app.color.compound_text_primary'))
    }
  }

  private summary(): Summary[] {
    return [{ key: this.vm.selected.reaction ?? '', names: [this.vm.selected.senderId ?? this.text($r('app.string.common_you'))] }]
  }

  private actionTarget(): MessageActionTarget {
    return { eventOrTransactionId: this.vm.selected.eventId ?? '', senderId: this.vm.selected.senderId ?? '',
      sentTimeFull: this.vm.selected.time ?? '', body: this.vm.selected.body ?? '', displayEmojiReactions: true,
      recentEmojis: [], highlightedEmojis: [], actions: [] }
  }

  @Builder
  private eventOverlays() {
    if (this.overlayName === 'ConfirmationDialog2') {
      ConfirmationDialog2({ linkText: this.vm.selected.body, linkUrl: this.vm.selected.body,
        onConfirm: () => { this.overlayName = '' }, onDismiss: () => { this.overlayName = '' } })
    } else if (this.overlayName === 'ConfirmationDialog3') {
      ElementEndPollConfirmationDialog({ onConfirm: () => { this.overlayName = '' },
        onDismiss: () => { this.overlayName = '' } })
    } else if (this.overlayName === 'CustomReactionBottomSheet') {
      CustomReactionBottomSheet({ targetState: 'success', eventOrTransactionId: this.vm.selected.eventId,
        onDismiss: () => { this.overlayName = '' },
        onSelectEmoji: async (_id: string, emoji: string) => { await this.vm.react(emoji) } })
    } else if (this.overlayName === 'MessageActionsDialog') {
      MessageActionsDialog({ target: this.actionTarget(), onDismiss: () => { this.overlayName = '' },
        onSelectAction: (action: string, _id: string) => this.event(this.vm.selected, action),
        onEmojiReactionClick: async (emoji: string, _id: string) => { await this.vm.react(emoji) },
        onCustomReactionClick: (_id: string) => { this.overlayName = 'CustomReactionBottomSheet' } })
    } else if (this.overlayName === 'ErrorDialog8') {
      ElementAsyncActionErrorDialog({ content: this.text($r('app.string.error_unknown')),
        onErrorDismiss: () => { this.overlayName = '' } })
    } else if (this.overlayName === 'AlertDialog') {
      ElementAlertDialog({ content: this.vm.selected.body,
        onDismiss: () => { this.overlayName = '' } })
    } else if (this.overlayName === 'ProgressDialog') {
      ElementProgressDialog({ text: this.text($r('app.string.common_sending')) })
    } else if (this.overlayName === 'ModalBottomSheet') {
      Stack({ alignContent: Alignment.Bottom }) {
        Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
          .onClick(() => { this.overlayName = '' })
        ElementModalBottomSheetContent({ content: (): void => this.verifiedFailure() })
      }.width('100%').height('100%').hitTestBehavior(HitTestMode.Block)
    }
  }

  @Builder
  private verifiedFailure() {
    Text($r('app.string.common_error')).fontSize(18).padding(16)
    Text(this.vm.selected.body).padding(16)
  }

  @Builder
  sheetView() {
    Column() {
      if (this.sheet === 'attachments') {
        this.sourceItem($r('app.media.ic_compound_take_photo'), $r('app.string.screen_room_attachment_source_camera_photo'), 'camera_photo')
        this.sourceItem($r('app.media.ic_compound_video_call'), $r('app.string.screen_room_attachment_source_camera_video'), 'camera_video')
        this.sourceItem($r('app.media.ic_compound_image'), $r('app.string.screen_room_attachment_source_gallery'), 'gallery')
        this.sourceItem($r('app.media.ic_compound_attachment'), $r('app.string.screen_room_attachment_source_files'), 'files')
        if (this.vm.room.canShareLocation !== false) { this.sourceItem($r('app.media.ic_compound_location_pin'), $r('app.string.screen_room_attachment_source_location'), 'location') }
        this.sourceItem($r('app.media.ic_compound_polls'), $r('app.string.screen_room_attachment_source_poll'), 'poll')
        this.sourceItem($r('app.media.ic_compound_text_formatting'), $r('app.string.screen_room_attachment_text_formatting'), 'format')
      } else if (this.sheet === 'seen') {
        Text($r('app.string.common_seen_by')).fontSize(16).fontColor($r('app.color.compound_text_primary')).padding(16)
        ElementMatrixUserRow({ matrixUser: { userId: this.vm.selected.seenBy ?? '' } }) {
          Text(this.vm.selected.time).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
        }
      } else if (this.sheet === 'summary') {
        ElementReactionSummaryView({ state: {
          target: this.summary(),
          eventSink: 'dismiss'
        } }).height(280)
      }
    }.width('100%').padding({ bottom: 32 }).alignItems(HorizontalAlign.Start)
  }

  @Builder
  header() {
    Row({ space: 8 }) {
      ElementBackButton({ uiOnClick: () => this.pathStack.pop() })
      Row({ space: 8 }) {
        if (!this.vm.room.thread) {
          ElementAvatar({ avatarData: { id: this.vm.room.roomId ?? '', name: this.vm.room.roomName,
            url: this.vm.room.avatarUrl, size: 32 } })
        }
        Text(this.vm.room.thread ? $r('app.string.common_thread') : this.vm.room.roomName || $r('app.string.common_no_room_name'))
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
      }.height(48).layoutWeight(1).onClick(() => {
        this.pathStack.pushPathByName('RoomDetailsPage', { roomId: this.vm.room.roomId } as RouteArgs)
      })
      if (this.vm.room.showThreads) {
        Image($r('app.media.ic_compound_threads_solid')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
          .onClick(() => {
            // UNWIRED: MessagesView.kt:477 — thread list is outside the route manifest.
          })
      }
      if (!this.vm.room.thread) {
        Image($r('app.media.ic_compound_video_call')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
          .onClick(() => {
            // UNWIRED: MessagesView.kt:490 — call service callback is outside this unit.
          })
      }
    }.width('100%').height(64).padding({ left: 4, right: 16 })
      .background(elementTheme.canvas(), { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
    if (!this.vm.room.thread && this.vm.room.pins?.length) {
      Row({ space: 10 }) {
        Image($r('app.media.ic_compound_pin_solid')).width(20).height(20).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_secondary')))
        Column() {
          Text($r('app.string.screen_room_pinned_banner_indicator', (this.vm.pin + 1).toString(),
            this.vm.room.pins.length.toString())).fontSize(12).fontColor($r('app.color.compound_text_action_accent'))
          Text(this.vm.room.pins[this.vm.pin].body).fontSize(14).fontColor($r('app.color.compound_text_primary')).maxLines(1)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start).onClick(() => {
          this.focus(this.vm.room.pins?.[this.vm.pin].eventId ?? '')
          this.vm.pin = (this.vm.pin + 1) % (this.vm.room.pins?.length ?? 1)
        })
        Text($r('app.string.screen_room_pinned_banner_view_all_button_title')).fontColor($r('app.color.compound_text_action_accent'))
          .onClick(() => this.pathStack.pushPathByName('PinnedMessagesPage', { roomId: this.vm.room.roomId },
            (popInfo: PopInfo) => {
              const result = popInfo.result as Record<string, string> | undefined
              if (result?.eventId) this.focus(result.eventId)
            }))
      }.width('100%').height(64).padding({ left: 26, right: 16 })
    }
    if (this.vm.live && !this.vm.room.thread) {
      Row({ space: 8 }) {
        Image($r('app.media.ic_compound_location_pin')).width(24).height(24)
        Text(this.vm.live).layoutWeight(1).fontColor($r('app.color.compound_text_primary'))
          .onClick(() => this.pathStack.pushPathByName('ShowLocationPage', { roomId: this.vm.room.roomId } as RouteArgs))
        Image($r('app.media.ic_compound_stop_solid')).width(24).height(24).onClick(() => { this.vm.live = '' })
      }.padding(16)
    }
  }

  @Builder
  jump(up: boolean) {
    Image(up ? $r('app.media.ic_compound_chevron_up') : $r('app.media.ic_compound_chevron_down')).width(36).height(36).padding(6)
      .supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_secondary'))).backgroundColor(elementTheme.canvas())
      .border({ radius: 18, width: 1, color: $r('app.color.compound_border_disabled') })
      .accessibilityText(up ? $r('app.string.a11y_jump_to_unread_messages') : $r('app.string.a11y_jump_to_bottom')).accessibilityDescription(up ? $r('app.string.a11y_jump_to_unread_messages') : $r('app.string.a11y_jump_to_bottom'))
      .gesture(GestureGroup(GestureMode.Exclusive,
        LongPressGesture().onAction(() => { this.showMark = true }),
        TapGesture().onAction(() => {
          if (up) { this.timeline.scrollToIndex(this.vm.unread, true, ScrollAlign.CENTER) }
          else { this.timeline.scrollEdge(Edge.Bottom) }
        })))
  }

  @Builder
  history() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      List({ scroller: this.timeline }) {
        ForEach(this.vm.items, (item: MessageEventData, index: number) => {
          ListItem() {
            ElementTimelineItemRow({ timelineItem: item, focusedEventId: this.vm.focused,
              isLastOutgoingMessage: item.isMine && index === this.vm.items.length - 1,
              onSwipeToReply: () => this.event(item, 'reply'), onLongClick: () => this.event(item, 'actions'),
              onContentClick: () => {
                if (item.kind === 'location') {
                  this.pathStack.pushPathByName('ShowLocationPage', { roomId: this.vm.room.roomId, eventId: item.eventId } as RouteArgs)
                }
              },
              onLinkClick: () => this.event(item, 'link'), onLinkLongClick: () => this.event(item, 'link'),
              inReplyToClick: (id: string) => this.focus(id),
              onReactionClick: async (key: string) => { this.vm.selected = item; await this.vm.react(key) },
              onReactionLongClick: () => { this.vm.selected = item; this.openSheet('summary') },
              onMoreReactionsClick: () => this.event(item, 'more'),
              onReadReceiptClick: () => { this.vm.selected = item; this.openSheet('seen') },
              eventSink: (action: Object) => this.event(item, action.toString()) })
          }
        }, (item: MessageEventData, index: number) => [item.eventId, item.kind, item.body, item.uri,
          item.images?.join(','), item.progress, item.waveform?.join(','), item.choices?.join(','),
          item.isMine, item.isDm, item.grouped, item.senderId, item.displayName, item.time,
          item.reply, item.replyId, item.failed, item.shield, item.reaction, item.seenBy,
          index, this.vm.items.length].join('|'))
      }.width('100%').constraintSize({ maxHeight: '100%' }).padding({ top: 64, bottom: 8 })
        .onScrollIndex((first, last) => { this.bottomJump = this.vm.items.length - last > 11 })
      Column({ space: 12 }) {
        if (this.showMark) {
          Text($r('app.string.action_mark_as_read')).padding(12).fontColor($r('app.color.compound_text_primary')).backgroundColor($r('app.color.compound_bg_canvas_default_level1'))
            .border({ radius: 8, width: 1, color: $r('app.color.compound_border_disabled') })
            .onClick(() => { this.vm.unread = -1; this.showMark = false })
        }
        if (this.vm.unread >= 0) { this.jump(true) }
        Stack() { if (this.bottomJump) { this.jump(false) } }.width(36).height(36)
      }.alignItems(HorizontalAlign.End).margin({ right: 24, bottom: 16 })
    }.layoutWeight(1).width('100%')
  }

  @Builder
  composer() {
    if (this.vm.room.successorRoom) {
      ElementComposerAlertMolecule({ content: this.text($r('app.string.screen_room_timeline_tombstoned_room_message')),
        submitText: this.text($r('app.string.screen_room_timeline_tombstoned_room_action')), onSubmitClick: () => {
          this.pathStack.pushPathByName('LoadingRoomPage', { roomId: this.vm.room.successorRoom } as RouteArgs)
        } })
    } else if (this.vm.room.canSend === false) {
      Text($r('app.string.screen_room_timeline_no_permission_to_post')).width('100%').fontColor($r('app.color.compound_text_secondary'))
        .backgroundColor($r('app.color.compound_bg_subtle_secondary')).padding(16)
    } else {
      if (this.vm.room.verificationWarning) {
        ElementComposerAlertMolecule({ level: 'Critical', content: this.vm.room.verificationWarning, showIcon: true })
      }
      ElementTextComposer({ draft: this.vm.draft, encrypted: this.vm.room.encrypted ?? true,
        recordAllowed: this.vm.voiceAllowed, reply: this.vm.reply?.body, showTextFormatting: this.formatting,
        isInThreadTimeline: this.vm.room.thread ?? false, onDraftChange: (v: string) => { this.vm.draft = v },
        onDismissTextFormatting: () => { this.formatting = false },
        onResetComposerMode: () => { this.vm.reply = undefined },
        onAddAttachment: () => this.openSheet('attachments'),
        onVoiceRecorderEvent: () => { if (!this.vm.voiceAllowed) { this.vm.dialog = 'permission' } },
        onSendVoiceMessage: async () => { if (await this.vm.send('voice')) this.timeline.scrollEdge(Edge.Bottom) },
        onSendMessage: async () => { if (await this.vm.send()) this.timeline.scrollEdge(Edge.Bottom) } })
        .enabled(!this.vm.room.verificationWarning)
    }
  }

  @Builder
  skinPicker() {
    Row({ space: 2 }) {
      ForEach(this.skinOptions, (value: string) => {
        Text(value).fontSize(32).width(48).height(48).textAlign(TextAlign.Center).borderRadius(12)
          .backgroundColor(this.vm.selected.reaction === value ? $r('app.color.compound_bg_action_primary_rest') : Color.Transparent)
          .onClick(async () => {
            await this.vm.react(value)
            this.skinVisible = false
            this.overlayName = ''
          })
      }, (value: string) => value)
    }.padding(4).backgroundColor($r('app.color.compound_bg_canvas_default')).borderRadius(12)
  }

  @Builder
  dialogs() {
    if (this.vm.dialog === 'loading') {
      ElementProgressDialog({ onDismissRequest: () => { this.vm.dialog = '' } })
    } else if (this.vm.dialog === 'missing' || this.vm.dialog === 'voiceFailure' || this.vm.dialog === 'maps') {
      ElementErrorDialog({ title: this.text(this.vm.dialog === 'maps' ? $r('app.string.vulkan_not_supported_dialog_title_android') : $r('app.string.common_error')),
        content: this.text(this.vm.dialog === 'maps' ? $r('app.string.vulkan_not_supported_dialog_content_android') :
          this.vm.dialog === 'missing' ? $r('app.string.error_message_not_found') : $r('app.string.error_failed_uploading_voice_message')),
        onDismiss: () => { this.vm.dialog = '' } })
    } else if (this.vm.dialog === 'failed') {
      ElementConfirmationDialog({ title: this.text($r('app.string.common_sending_failed')),
        content: this.vm.room.failureMessage ?? this.text($r('app.string.error_sending_failure_unknown')),
        submitText: this.text($r('app.string.action_retry')), thirdButtonText: this.text($r('app.string.action_remove_message')),
        onThirdButtonClick: () => { this.vm.dialog = 'remove' },
        onDismiss: () => { this.vm.dialog = '' }, onSubmitClick: async () => { await this.vm.retry() } })
    } else if (this.vm.dialog === 'remove') {
      ElementTextFieldDialog({ title: this.text($r('app.string.screen_room_confirm_removal_title')),
        placeholder: this.text($r('app.string.screen_room_confirm_removal_reason_placeholder')),
        supportingText: this.text($r('app.string.screen_room_confirm_removal_reason_supporting_text')),
        submitText: this.text($r('app.string.action_remove')), destructiveSubmit: true,
        onSubmit: async () => { await this.vm.remove() }, onDismissRequest: () => { this.vm.dialog = '' } })
    } else if (this.vm.dialog === 'reinvite') {
      ElementConfirmationDialog({ title: this.text($r('app.string.screen_room_invite_again_alert_title')),
        content: this.text($r('app.string.screen_room_invite_again_alert_message')), submitText: this.text($r('app.string.action_invite')),
        onSubmitClick: () => { this.vm.dialog = '' }, onDismiss: () => { this.vm.dialog = '' } })
    } else if (this.vm.dialog === 'permission') {
      ElementConfirmationDialog({
        content: this.text($r('app.string.error_missing_microphone_voice_rationale_android')).replace('%1$s', this.text($r('app.string.app_name'))).replace('%s', this.text($r('app.string.app_name'))),
        submitText: this.text($r('app.string.action_continue')), onSubmitClick: () => {
          // TODO(data-layer) Request microphone access through the voice service.
          this.vm.voiceAllowed = true
          this.vm.dialog = ''
        }, onDismiss: () => { this.vm.dialog = '' } })
    }
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          this.header()
          this.history()
          this.composer()
        }.width('100%').height('100%')
          .bindSheet($$this.visible, this.sheetView(), { height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: $r('app.color.compound_bg_canvas_default') })
        this.dialogs()
        this.eventOverlays()
        if (this.skinVisible) { this.skinPicker() }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.open((ctx.pathInfo.param as RoomTimeline) ?? {})
        if (this.vm.dialog === 'verifiedFailure') {
          // OVERLAY: ModalBottomSheet
          this.overlayName = 'ModalBottomSheet'
        } else if (this.vm.dialog === 'uploading') {
          // OVERLAY: ProgressDialog
          this.overlayName = 'ProgressDialog'
        } else if (this.vm.dialog === 'uploadFailed') {
          // OVERLAY: ErrorDialog8
          this.overlayName = 'ErrorDialog8'
        }
      })
      .onShown(() => {
        if (this.vm.focused) { this.focus(this.vm.focused) }
        else { this.timeline.scrollEdge(Edge.Bottom) }
      })
      .onBackPressed(() => {
        if (this.overlayName) { this.overlayName = ''; return true }
        if (this.vm.dialog) { this.vm.dialog = ''; return true }
        if (this.formatting) { this.formatting = false; return true }
        if (this.vm.reply) { this.vm.reply = undefined; return true }
        return false
      })
  }
}
