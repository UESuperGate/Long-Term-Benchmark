export interface ShareRoom {
  roomId: string
  name: string
  avatarUrl?: string
  canonicalAlias?: string
  otherUserId?: string
  isDm?: boolean
}

export interface SharePageParams {
  rooms?: ShareRoom[]
  plainText?: string
  uris?: string[]
  caption?: string
}
