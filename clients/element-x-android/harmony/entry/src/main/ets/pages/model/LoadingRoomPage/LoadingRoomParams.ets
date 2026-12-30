import { RoomTimeline } from '../MessagesPage/RoomTimeline'

export interface LoadingRoomResolved extends RoomTimeline {
  roomId: string
  isSpace: boolean
}

export interface LoadingRoomParams {
  roomId?: string
  eventId?: string
  joinedRoom?: LoadingRoomResolved
  getJoinedRoom?: (roomId: string) => Promise<LoadingRoomResolved | undefined>
}
