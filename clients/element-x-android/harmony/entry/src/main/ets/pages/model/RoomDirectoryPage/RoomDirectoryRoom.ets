export interface RoomDirectoryRoom {
  roomId: string
  name?: string
  alias?: string
  topic?: string
  avatarUrl?: string
  joinRule: 'PUBLIC' | 'KNOCK' | 'RESTRICTED' | 'KNOCK_RESTRICTED' | 'INVITE' | 'UNKNOWN'
  numberOfMembers: number
}

export function directoryRoomName(room: RoomDirectoryRoom): string {
  return room.name || room.alias || room.roomId
}

export function directoryRoomDescription(room: RoomDirectoryRoom): string {
  if (room.topic) { return room.topic }
  if (room.name && room.alias) { return room.alias }
  if (!room.name && !room.alias) { return '' }
  return room.roomId
}
