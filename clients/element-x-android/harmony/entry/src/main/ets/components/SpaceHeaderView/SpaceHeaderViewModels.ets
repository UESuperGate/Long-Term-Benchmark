export interface AvatarData {
  id: string
  name?: string
  url?: string
  size: number
}

export interface MatrixUser {
  userId: string
  displayName?: string
  avatarUrl?: string
  displayedStatus?: Object
  rawStatus?: UserStatus
}

export interface UserStatus {
  emoji: string
  text: string
}
