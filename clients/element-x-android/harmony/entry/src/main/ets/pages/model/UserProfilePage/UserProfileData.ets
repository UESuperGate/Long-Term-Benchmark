export interface UserProfilePageParams {
  userId: string
  userName?: string
  avatarUrl?: string
  displayedStatus?: string
  isCurrentUser?: boolean
  dmRoomId?: string
  canCall?: boolean
  verificationState?: string
  isBlocked?: boolean
}
