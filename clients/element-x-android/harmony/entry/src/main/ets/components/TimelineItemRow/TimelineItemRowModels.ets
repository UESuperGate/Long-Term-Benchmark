export interface TimelineProtectionState {
  protectionState: Object
  eventSink: Object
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
