export type JoinContent = 'loading' | 'dismissing' | 'failure' | 'unknown' | 'loaded'
export type JoinStatus = 'none' | 'invited' | 'banned' | 'knocked' | 'canKnock' | 'canJoin' | 'needInvite' | 'restricted' | 'unknown' | 'unauthorized'

export interface JoinRoomPreview {
  roomId: string
  name?: string
  topic?: string
  alias?: string
  memberCount?: number
  avatarUrl?: string
  isSpace: boolean
  isPublicSpace: boolean
  inviterName?: string
  inviterId?: string
  inviterAvatarUrl?: string
  banSender?: string
  banReason?: string
}
