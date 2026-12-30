export interface InvitableUser {
  userId: string
  displayName?: string
  avatarUrl?: string
  isAlreadyInvited?: boolean
  isAlreadyJoined?: boolean
  isUnresolved?: boolean
}

export interface InvitePeoplePageParams {
  roomId?: string
  roomState?: 'loading' | 'success' | 'failure'
  suggestions?: InvitableUser[]
  searchResults?: InvitableUser[]
}
