export interface AddPeopleUser {
  userId: string
  displayName?: string
  avatarUrl?: string
  isAlreadyInvited?: boolean
  isAlreadyJoined?: boolean
  isUnresolved?: boolean
}

export interface AddPeoplePageParams {
  roomId?: string
  suggestions?: AddPeopleUser[]
  searchResults?: AddPeopleUser[]
  roomState?: 'loading' | 'success' | 'failure'
}
