export interface RoomDetailsEditParams {
  roomId?: string
  rawName?: string
  topic?: string
  avatarUrl?: string
  isSpace?: boolean
  canChangeName?: boolean
  canChangeTopic?: boolean
  canChangeAvatar?: boolean
  saveChanges?: (roomId: string, name?: string, topic?: string, avatarUrl?: string) => Promise<void>
}

export type RoomDetailsSaveState = 'idle' | 'loading' | 'failure' | 'confirming' | 'success'
