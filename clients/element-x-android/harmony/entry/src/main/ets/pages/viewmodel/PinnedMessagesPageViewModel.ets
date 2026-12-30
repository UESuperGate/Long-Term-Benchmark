import { PinnedMessage, PinnedMessagesPageParams } from '../model/PinnedMessagesPage/PinnedMessage'

@ObservedV2
export class PinnedMessagesPageViewModel {
  @Trace state: string = 'loading'
  @Trace messages: PinnedMessage[] = []
  @Trace displayThreadSummaries: boolean = false
  @Trace selectedEventId: string = ''
  @Trace showActions: boolean = false
  @Trace showCustomReaction: boolean = false
  roomId: string = ''
  private params?: PinnedMessagesPageParams

  load(params?: PinnedMessagesPageParams): void {
    this.params = params
    this.roomId = params?.roomId ?? ''
    this.messages = params?.messages ?? []
    this.displayThreadSummaries = params?.displayThreadSummaries ?? false
    this.state = params?.state ?? (params?.messages ? (this.messages.length ? 'filled' : 'empty') : 'loading')
  }
  showActionsFor(eventId: string): void {
    this.selectedEventId = eventId
    this.showActions = true
  }
  showReactionsFor(eventId: string): void {
    this.selectedEventId = eventId
    this.showCustomReaction = true
  }
  async handleAction(action: string): Promise<void> {
    if (!this.selectedEventId || !this.params?.handleAction) return
    try {
      await this.params.handleAction(this.selectedEventId, action)
      this.showActions = false
    } catch (error) {
      console.error(`Pinned message action failed: ${String(error)}`)
    }
  }
  async toggleReaction(key: string): Promise<void> {
    if (!this.selectedEventId || !this.params?.toggleReaction) return
    try {
      await this.params.toggleReaction(this.selectedEventId, key)
      this.showCustomReaction = false
    } catch (error) {
      console.error(`Pinned message reaction failed: ${String(error)}`)
    }
  }
}
