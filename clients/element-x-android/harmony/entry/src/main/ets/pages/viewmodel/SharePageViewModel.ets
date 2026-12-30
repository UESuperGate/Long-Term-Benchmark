import { ShareRoom, SharePageParams } from '../model/SharePage/ShareRoom'

export interface ShareService {
  searchJoinedRooms(query: string): Promise<ShareRoom[]>
  sendText(roomId: string, text: string): Promise<void>
  sendMedia(roomId: string, uri: string, caption: string): Promise<void>
  completeShare(): Promise<void>
}

@ObservedV2
export class SharePageViewModel {
  @Trace rooms: ShareRoom[] = []
  @Trace query: string = ''
  @Trace searchActive: boolean = false
  @Trace selectedIds: string[] = []
  @Trace shareState: string = 'idle'
  @Trace plainText: string = ''
  @Trace uris: string[] = []
  @Trace caption: string = ''
  readonly maxRooms: number = 10
  private service?: ShareService
  private searchGeneration: number = 0

  setService(service: ShareService): void {
    this.service = service
    this.refreshRooms()
  }

  load(params: SharePageParams): void {
    this.rooms = params.rooms ?? []
    this.plainText = params.plainText ?? ''
    this.uris = params.uris ?? []
    this.caption = params.caption ?? ''
    if (this.service) this.refreshRooms()
  }
  setQuery(query: string): void { this.query = query; this.searchActive = query.length > 0; this.refreshRooms() }
  private async refreshRooms(): Promise<void> {
    const service = this.service
    if (!service) return
    const generation = ++this.searchGeneration
    try {
      const rooms = await service.searchJoinedRooms(this.query)
      if (generation === this.searchGeneration) this.rooms = rooms
    } catch (_) {
      if (generation === this.searchGeneration) this.shareState = 'error'
    }
  }
  toggleSearch(): void { this.searchActive = !this.searchActive; if (!this.searchActive) this.query = '' }
  toggleRoom(roomId: string): void {
    const current = this.selectedIds.indexOf(roomId)
    if (current >= 0) { this.selectedIds = this.selectedIds.filter((id: string) => id !== roomId) }
    else if (this.selectedIds.length < this.maxRooms) { this.selectedIds = [...this.selectedIds, roomId] }
  }
  isSelected(roomId: string): boolean { return this.selectedIds.indexOf(roomId) >= 0 }
  visibleRooms(): ShareRoom[] {
    const q = this.query.toLocaleLowerCase()
    if (!q) return this.rooms
    return this.rooms.filter((room: ShareRoom) => room.name.toLocaleLowerCase().includes(q) ||
      (room.canonicalAlias ?? '').toLocaleLowerCase().includes(q))
  }
  selectedRooms(): ShareRoom[] {
    const result: ShareRoom[] = []
    for (const id of this.selectedIds) {
      const room = this.rooms.find((item: ShareRoom) => item.roomId === id)
      if (room !== undefined) result.push(room)
    }
    return result
  }
  async send(onSuccess?: (roomIds: string[]) => void): Promise<void> {
    if (this.selectedIds.length === 0 || this.shareState === 'progress') return
    const service = this.service
    if (!service || (!this.plainText && !this.uris.length)) { this.shareState = 'error'; return }
    const ids = this.selectedIds.slice()
    this.shareState = 'progress'
    let failed = false
    try {
      for (const roomId of ids) {
        if (this.uris.length) {
          for (const uri of this.uris) {
            try { await service.sendMedia(roomId, uri, this.caption) } catch (_) { failed = true }
          }
        } else {
          try { await service.sendText(roomId, this.plainText) } catch (_) { failed = true }
        }
      }
      await service.completeShare()
      if (failed) this.shareState = 'error'
      else {
        this.shareState = 'success'
        onSuccess?.(ids)
      }
    } catch (_) {
      this.shareState = 'error'
    }
  }
  clearError(): void { this.shareState = 'idle' }
}
