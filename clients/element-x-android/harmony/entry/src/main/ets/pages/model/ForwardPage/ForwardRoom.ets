export interface ForwardRoom {
  roomId: string
  currentUserMembership?: string
  name?: string
  canonicalAlias?: string
  dmUserId?: string
  avatarUrl?: string
}

export interface ForwardParams {
  eventId?: string
  fromPinnedEvents?: boolean
  rooms?: ForwardRoom[]
  forwardEvent?: (eventId: string, roomIds: string[]) => Promise<void>
}
