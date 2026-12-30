import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementTimelineItemRow } from '../components/TimelineItemRow/TimelineItemRow'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { elementTheme } from '../components/ElementTheme'
import { PinnedMessage, PinnedMessagesPageParams } from './model/PinnedMessagesPage/PinnedMessage'
import { PinnedMessagesPageViewModel } from './viewmodel/PinnedMessagesPageViewModel'
import { MessageActionsDialog } from './components/MessageActionsDialog/MessageActionsDialog'
import { CustomReactionBottomSheet } from './components/CustomReactionBottomSheet/CustomReactionBottomSheet'

@Builder
export function PinnedMessagesPageBuilder() { PinnedMessagesPage() }

@ComponentV2
export struct PinnedMessagesPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: PinnedMessagesPageViewModel = new PinnedMessagesPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private title(): string {
    if (this.vm.state !== 'filled') return this.str($r('app.string.screen_pinned_timeline_screen_title_empty'))
    const res = $r('app.plural.screen_pinned_timeline_screen_title')
    const count = this.vm.messages.length
    const value = this.getUIContext().getHostContext()?.resourceManager.getPluralStringValueSync(res.id, count) ?? ''
    return value.replace('%1$d', count.toString())
  }
  private openEvent(eventId: string): void {
    // PinnedMessagesListNode.kt:121 delegates handleEventClick to the room timeline host.
    this.pathStack.pop({ eventId: eventId })
  }

  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }
  @Builder
  private emptyState() {
    Column() {
      ElementIconTitleSubtitleMolecule({
        iconStyle: $r('app.media.ic_compound_pin'),
        title: this.str($r('app.string.screen_pinned_timeline_empty_state_headline')),
        subTitle: this.str($r('app.string.screen_pinned_timeline_empty_state_description'))
          .replace('%1$s', this.str($r('app.string.action_pin')))
      })
    }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      .padding({ left: 32, right: 32, top: 48, bottom: 48 })
  }
  @Builder
  private pinnedRow(message: PinnedMessage) {
    ElementTimelineItemRow({ timelineItem: message, timelineMode: 'PinnedEvents',
      displayThreadSummaries: this.vm.displayThreadSummaries,
      onContentClick: () => this.openEvent(message.eventId),
      onLongClick: () => this.vm.showActionsFor(message.eventId),
      onReactionClick: async (key: string) => {
        this.vm.selectedEventId = message.eventId
        await this.vm.toggleReaction(key)
      },
      onMoreReactionsClick: () => this.vm.showReactionsFor(message.eventId),
      onLinkClick: () => this.openEvent(message.eventId),
      onGalleryItemClick: () => this.openEvent(message.eventId) })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: this.title(), navigationIcon: () => { this.backButton() } })
          if (this.vm.state === 'loading') {
            Column() { LoadingProgress().width(32).height(32) }
              .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          } else if (this.vm.state === 'empty') {
            this.emptyState()
          } else if (this.vm.state === 'filled') {
            List() {
              ForEach(this.vm.messages, (message: PinnedMessage) => {
                ListItem() { this.pinnedRow(message) }
              }, (message: PinnedMessage) => message.eventId + ':' + (message.body ?? '') + ':' + (message.reaction ?? ''))
            }.width('100%').layoutWeight(1)
              .padding({ top: 8, bottom: 8 })
          }
        }.width('100%').height('100%')
        if (this.vm.state === 'failed') {
          ElementErrorDialog({ title: this.str($r('app.string.error_unknown')),
            content: this.str($r('app.string.error_failed_loading_messages')),
            onSubmit: () => this.pathStack.pop() })
        }
        if (this.vm.showActions && this.vm.selectedEventId) {
          MessageActionsDialog({ target: { eventOrTransactionId: this.vm.selectedEventId,
            senderId: this.vm.messages.find((message: PinnedMessage) => message.eventId === this.vm.selectedEventId)?.senderId ?? '',
            sentTimeFull: '', body: this.vm.messages.find((message: PinnedMessage) => message.eventId === this.vm.selectedEventId)?.body ?? '',
            displayEmojiReactions: true, recentEmojis: [], highlightedEmojis: [], actions: [] },
            onDismiss: () => { this.vm.showActions = false },
            onSelectAction: async (action: string) => { await this.vm.handleAction(action) },
            onCustomReactionClick: (_id: string) => { this.vm.showActions = false; this.vm.showCustomReaction = true } })
        }
        if (this.vm.showCustomReaction && this.vm.selectedEventId) {
          CustomReactionBottomSheet({ targetState: 'success', eventOrTransactionId: this.vm.selectedEventId,
            onDismiss: () => { this.vm.showCustomReaction = false },
            onSelectEmoji: async (_id: string, emoji: string) => { await this.vm.toggleReaction(emoji) } })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as PinnedMessagesPageParams)
      })
  }
}
