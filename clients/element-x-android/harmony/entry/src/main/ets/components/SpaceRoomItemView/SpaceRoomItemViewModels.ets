export interface SpaceRoom {
  rawName?: string
  displayName: string
  avatarUrl?: string
  canonicalAlias?: string
  childrenCount: number
  guestCanJoin: boolean
  heroes: MatrixUser[]
  joinRule?: Object
  numJoinedMembers: number
  roomId: Object
  roomType: Object
  state?: Object
  topic?: string
  worldReadable: boolean
  via: string[]
  isDirect?: boolean
  isDm?: boolean
}

export interface MatrixUser {
  userId: string
  displayName?: string
  avatarUrl?: string
  displayedStatus?: Object
  rawStatus?: Object
}
