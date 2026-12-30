import { SpaceParams } from '../model/SpacePage/SpaceParams'
import { SpaceRoom } from '../../components/SpaceRoomItemView/SpaceRoomItemViewModels'

export interface SpaceBackend {
  joinRoom(roomId: string): Promise<void>
  acceptInvite(roomId: string): Promise<void>
  declineInvite(roomId: string): Promise<void>
  removeChild(spaceId: string, roomId: string): Promise<void>
}

@ObservedV2
export class SpacePageViewModel {
  @Trace info: SpaceParams = {}
  @Trace rooms: SpaceRoom[] = []
  @Trace loading: boolean = true
  @Trace managing: boolean = false
  @Trace selected: string[] = []
  @Trace joining: string[] = []
  @Trace failed: boolean = false
  @Trace decline?: SpaceRoom
  @Trace confirm: boolean = false
  // OVERLAY: ProgressDialog
  @Trace progress: boolean = false
  // OVERLAY: RetryDialog
  @Trace retry: boolean = false
  private failureTimer: number = -1
  private backend?: SpaceBackend

  setBackend(backend: SpaceBackend): void { this.backend = backend }

  load(params: SpaceParams): void {
    this.info = params
    this.rooms = (params.children ?? []).filter((item: SpaceRoom) =>
      !(item.state === 'LEFT' && item.joinRule === 'Invite'))
    this.loading = params.keepPaging ?? false
  }

  visible(): SpaceRoom[] {
    return this.managing ? this.rooms.filter((item: SpaceRoom) => item.roomType !== 'Space') : this.rooms
  }

  manage(active: boolean): void {
    this.selected = []
    this.managing = active
  }

  toggle(id: string): void {
    this.selected = this.selected.includes(id) ? this.selected.filter((key: string) => key !== id) : this.selected.concat(id)
  }

  async remove(): Promise<void> {
    this.confirm = false
    this.retry = false
    this.progress = true
    const ids = this.selected.slice()
    const removed: string[] = []
    const backend = this.backend
    const spaceId = this.info.roomId
    if (backend && spaceId) {
      await Promise.all(ids.map(async (id: string) => {
        try {
          await backend.removeChild(spaceId, id)
          removed.push(id)
        } catch (_) {
          // Keep the failed room selected for retry.
        }
      }))
    }
    this.rooms = this.rooms.filter((room: SpaceRoom) => !removed.includes(String(room.roomId)))
    this.selected = ids.filter((id: string) => !removed.includes(id))
    this.progress = false
    this.retry = this.selected.length > 0
    if (!this.retry) this.manage(false)
  }

  async join(room: SpaceRoom, accepted?: () => void): Promise<void> {
    const id = String(room.roomId)
    if (this.joining.includes(id)) return
    this.joining = this.joining.concat(id)
    try {
      if (!this.backend) throw new Error('Space service unavailable')
      if (room.state === 'INVITED') await this.backend.acceptInvite(id)
      else await this.backend.joinRoom(id)
      room.state = 'JOINED'
      this.rooms = this.rooms.slice()
      accepted?.()
    } catch (_) {
      this.failed = true
      clearTimeout(this.failureTimer)
      this.failureTimer = setTimeout(() => { this.failed = false }, 2000)
    } finally {
      this.joining = this.joining.filter((key: string) => key !== id)
    }
  }

  async declineInvite(): Promise<void> {
    const room = this.decline
    if (!room) return
    try {
      if (!this.backend) throw new Error('Space service unavailable')
      await this.backend.declineInvite(String(room.roomId))
      room.state = 'LEFT'
      this.rooms = this.rooms.filter((item: SpaceRoom) => item !== room || room.joinRule !== 'Invite')
      this.decline = undefined
    } catch (_) {
      this.failed = true
    }
  }
}
