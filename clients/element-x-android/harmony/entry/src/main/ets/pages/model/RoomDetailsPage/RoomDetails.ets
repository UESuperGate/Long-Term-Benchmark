export interface RoomDetails {
  roomId?: string
  roomName?: string
  roomAlias?: string
  roomAvatarUrl?: string
  userId?: string
  status?: string
  verification?: string
  topic?: string
  memberCount?: number
  isEncrypted?: boolean
  history?: string
  isPublic?: boolean
  canEdit?: boolean
  canEditTopic?: boolean
  canInvite?: boolean
  canCall?: boolean
  canReport?: boolean
  canManage?: boolean
  canShowSecurity?: boolean
  knockRequestsCount?: number
  pinnedMessagesCount?: number | null
  verificationViolation?: boolean
  showDebugInfo?: boolean
  roomVersion?: string
  notifications?: boolean
  customMode?: boolean
  muted?: boolean
  isFavorite?: boolean
  hasNewContent?: boolean
  blocked?: boolean
  profileLoaded?: boolean
  pending?: string
  setMuted?: (muted: boolean) => Promise<void>
  performAction?: (action: string, reason?: string) => Promise<void>
}
