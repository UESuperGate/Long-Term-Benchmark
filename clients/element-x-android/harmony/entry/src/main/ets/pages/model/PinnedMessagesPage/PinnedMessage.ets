export interface PinnedMessage {
  eventId: string
  kind?: string
  body?: string
  senderId?: string
  displayName?: string
  time?: string
  reaction?: string
  uri?: string
  choices?: string[]
}

export interface PinnedMessagesPageParams {
  roomId?: string
  state?: string
  messages?: PinnedMessage[]
  displayThreadSummaries?: boolean
  handleAction?: (eventId: string, action: string) => Promise<void>
  toggleReaction?: (eventId: string, key: string) => Promise<void>
}
