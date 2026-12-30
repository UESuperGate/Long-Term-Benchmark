export interface InviteCandidate {
  userId: string
  displayName?: string
  avatarUrl?: string
  isAlreadyInvited?: boolean
  isAlreadyJoined?: boolean
  isUnresolved?: boolean
}

export interface InviteRoomSnapshot {
  roomId: string
  isDirect: boolean
  selfId: string
  members: InviteCandidate[]
  suggestions: InviteCandidate[]
}

export interface InvitePeopleService {
  room(roomId: string): Promise<InviteRoomSnapshot>
  searchUsers(term: string, limit: number): Promise<InviteCandidate[]>
  profile(userId: string): Promise<InviteCandidate | undefined>
  hasLocalIdentity(userId: string): Promise<boolean>
  invite(roomId: string, userId: string): Promise<void>
  createGroupFromDirect(roomId: string, userIds: string[]): Promise<string>
}
