export interface ConfigureParentSpace {
  roomId: string
  displayName: string
  canonicalAlias?: string
  avatarUrl?: string
  isPublic: boolean
}

export interface ConfigureRoomParams {
  isSpace?: boolean
  parentSpaceId?: string
  spaces?: ConfigureParentSpace[]
  homeserverName?: string
  knockEnabled?: boolean
  validateAddress?: (alias: string) => Promise<boolean>
  createRoom?: (draft: RoomCreateDraft) => Promise<string>
}

export interface RoomCreateDraft {
  isSpace: boolean
  name: string
  topic: string
  avatarUri: string
  parentSpaceId: string
  joinRule: RoomJoinRule
  address: string
}

export type RoomJoinRule = 'public' | 'knock' | 'private' | 'restricted' | 'knockRestricted'
export type RoomAddressValidity = 'unknown' | 'valid' | 'invalid' | 'notAvailable'
export type RoomCreateState = 'idle' | 'loading' | 'failure' | 'success'
