import { RoomTimeline } from '../model/MessagesPage/RoomTimeline'
import { MessageEventData } from '../../components/TimelineItemRow/TimelineItemRow'

@ObservedV2
export class MessagesPageViewModel {
  @Trace room: RoomTimeline = {}
  @Trace items: MessageEventData[] = []
  @Trace selected: MessageEventData = new MessageEventData()
  @Trace reply?: MessageEventData
  @Trace draft: string = ''
  @Trace focused: string = ''
  @Trace unread: number = -1
  @Trace pin: number = 0
  @Trace dialog: string = ''
  @Trace live: string = ''
  @Trace voiceAllowed: boolean = false

  open(room: RoomTimeline): void {
    this.room = room
    this.items = room.events ?? []
    this.unread = room.unreadIndex ?? -1
    this.focused = room.eventId ?? ''
    this.live = room.liveLocation ?? ''
    this.voiceAllowed = room.voiceAllowed ?? false
    this.dialog = room.reinvite ? 'reinvite' : room.dialog ?? ''
  }

  async send(kind: string = 'text'): Promise<boolean> {
    if (kind === 'voice' && this.room.voiceFailure) { this.dialog = 'voiceFailure'; return false }
    if (kind !== 'text') { this.dialog = 'voiceFailure'; return false }
    if (!this.draft.trim()) return false
    if (!this.room.sendText) { this.dialog = 'failed'; return false }
    const body = this.draft
    const replyId = this.reply?.eventId
    try {
      await this.room.sendText(body, replyId)
      this.draft = ''
      this.reply = undefined
      return true
    } catch (error) {
      console.error(`Message send failed: ${String(error)}`)
      this.dialog = 'failed'
      return false
    }
  }

  async remove(): Promise<void> {
    const eventId = this.selected.eventId
    this.dialog = ''
    if (!eventId || !this.room.redactEvent) return
    try {
      await this.room.redactEvent(eventId)
    } catch (error) {
      console.error(`Message removal failed: ${String(error)}`)
    }
  }

  async react(value: string): Promise<void> {
    const eventId = this.selected.eventId
    if (!eventId || !this.room.toggleReaction) return
    try {
      await this.room.toggleReaction(eventId, value)
    } catch (error) {
      console.error(`Reaction failed: ${String(error)}`)
    }
  }

  async retry(): Promise<void> {
    this.dialog = ''
    const eventId = this.selected.eventId
    if (!eventId || !this.room.retryEvent) return
    try {
      await this.room.retryEvent(eventId)
    } catch (error) {
      console.error(`Message retry failed: ${String(error)}`)
    }
  }
}
