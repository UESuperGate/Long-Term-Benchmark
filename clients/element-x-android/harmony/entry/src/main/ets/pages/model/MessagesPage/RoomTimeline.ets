import { MessageEventData } from '../../../components/TimelineItemRow/TimelineItemRow'

export interface RoomTimeline {
  roomId?: string
  roomName?: string
  avatarUrl?: string
  eventId?: string
  events?: MessageEventData[]
  pins?: MessageEventData[]
  unreadIndex?: number
  thread?: boolean
  showThreads?: boolean
  canSend?: boolean
  canShareLocation?: boolean
  mapsSupported?: boolean
  encrypted?: boolean
  verificationWarning?: string
  successorRoom?: string
  liveLocation?: string
  reinvite?: boolean
  voiceAllowed?: boolean
  voiceFailure?: boolean
  dialog?: string
  shieldMessage?: string
  failureMessage?: string
  sendText?: (body: string, replyId?: string) => Promise<void>
  redactEvent?: (eventId: string) => Promise<void>
  toggleReaction?: (eventId: string, key: string) => Promise<void>
  retryEvent?: (eventId: string) => Promise<void>
}
