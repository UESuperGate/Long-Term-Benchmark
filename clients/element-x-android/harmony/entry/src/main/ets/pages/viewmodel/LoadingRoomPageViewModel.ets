import { LoadingRoomParams, LoadingRoomResolved } from '../model/LoadingRoomPage/LoadingRoomParams'

@ObservedV2
export class LoadingRoomPageViewModel {
  @Trace failed: boolean = false
  private requestId: number = 0

  load(params: LoadingRoomParams, onLoaded: (room: LoadingRoomResolved) => void): void {
    this.cancel()
    this.failed = false
    const request = this.requestId
    if (params.joinedRoom) {
      onLoaded(params.joinedRoom)
    } else if (params.roomId && params.getJoinedRoom) {
      params.getJoinedRoom(params.roomId).then((room?: LoadingRoomResolved) => {
        if (request !== this.requestId) return
        if (room) onLoaded(room)
        else this.failed = true
      }).catch((error: Error) => {
        if (request !== this.requestId) return
        console.error(`Joined room lookup failed: ${error.message}`)
        this.failed = true
      })
    } else {
      this.failed = true
    }
  }

  cancel(): void {
    this.requestId += 1
  }
}
