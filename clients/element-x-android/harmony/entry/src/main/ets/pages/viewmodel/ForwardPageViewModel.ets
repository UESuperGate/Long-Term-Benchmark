import { ForwardParams, ForwardRoom } from '../model/ForwardPage/ForwardRoom'

@ObservedV2
export class ForwardPageViewModel {
  @Trace rooms: ForwardRoom[] = []
  @Trace selected: ForwardRoom[] = []
  @Trace active: boolean = false
  @Trace query: string = ''
  @Trace sending: boolean = false
  @Trace failed: boolean = false
  private params: ForwardParams = {}

  init(params: ForwardParams): void {
    this.params = params
    const seen: Set<string> = new Set<string>()
    this.rooms = (params.rooms ?? []).filter((room: ForwardRoom) => {
      if (room.currentUserMembership && room.currentUserMembership !== 'JOINED') return false
      if (seen.has(room.roomId)) return false
      seen.add(room.roomId)
      return true
    })
  }

  results(): ForwardRoom[] {
    const term = this.query.trim().toLowerCase()
    return this.rooms.filter((room: ForwardRoom) =>
      (room.name ?? room.canonicalAlias ?? room.dmUserId ?? '').toLowerCase().includes(term))
  }

  search(active: boolean): void {
    this.active = active
    if (!active) {
      this.query = ''
    }
  }

  checked(room: ForwardRoom): boolean {
    return this.selected.some((value: ForwardRoom) => value.roomId === room.roomId)
  }

  selectable(room: ForwardRoom): boolean {
    return this.selected.length < 10 || this.checked(room)
  }

  toggle(room: ForwardRoom): void {
    if (this.sending || !this.selectable(room)) {
      return
    }
    this.selected = this.checked(room) ?
      this.selected.filter((value: ForwardRoom) => value.roomId !== room.roomId) : this.selected.concat(room)
  }

  async send(done: (ids: string[]) => void): Promise<void> {
    if (this.sending || !this.selected.length || this.failed) {
      return
    }
    const ids = this.selected.map((room: ForwardRoom) => room.roomId)
    if (!this.params.eventId || !this.params.forwardEvent) {
      this.failed = true
      return
    }
    this.sending = true
    try {
      await this.params.forwardEvent(this.params.eventId, ids)
      this.sending = false
      done(ids)
    } catch (error) {
      console.error(`Forward failed: ${String(error)}`)
      this.sending = false
      this.failed = true
    }
  }
}
