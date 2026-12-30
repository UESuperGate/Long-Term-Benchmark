import { RoomDetails } from '../model/RoomDetailsPage/RoomDetails'
import { pasteboard } from '@kit.BasicServicesKit'

@ObservedV2
export class RoomDetailsPageViewModel {
  @Trace candidate: string = ''
  @Trace room: RoomDetails = {}
  @Trace muted: boolean = false
  @Trace favorite: boolean = false
  @Trace unread: boolean = false
  @Trace blocked: boolean = false
  @Trace dialog: string = ''
  @Trace section: string = ''
  @Trace report: string = ''
  @Trace role: string = 'admin'
  @Trace selected: boolean = false
  @Trace query: string = ''
  @Trace admin: boolean = false
  @Trace owner: boolean = false
  @Trace moderator: boolean = false
  @Trace customMode: boolean = false

  load(room?: RoomDetails): void {
    this.room = room ?? {}
    this.muted = this.room.muted ?? false
    this.customMode = this.room.customMode ?? false
    this.favorite = this.room.isFavorite ?? false
    this.unread = this.room.hasNewContent ?? false
    this.blocked = this.room.blocked ?? false
    this.dialog = this.room.pending ?? ''
  }

  subtitle(): string {
    return this.room.userId ?? this.room.roomAlias ?? ''
  }

  toggleMute(): void {
    if (!this.room.setMuted) { this.dialog = 'error'; return }
    const next = !this.muted
    this.room.setMuted(next).then(() => {
      this.muted = next
      this.customMode = next || (this.room.customMode ?? false)
    }).catch((error: Error) => {
      console.error(`Room mute failed: ${error.message}`)
      this.dialog = 'error'
    })
  }

  async copy(text: string): Promise<boolean> {
    try {
      await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text))
      return true
    } catch {
      return false
    }
  }

  openSection(value: string): void {
    this.section = value
    this.query = ''
    this.selected = value === 'owner' ? this.owner : value === 'admin' ? this.admin : this.moderator
  }

  back(): boolean {
    if (this.dialog) {
      this.dialog = ''
      return true
    }
    if (!this.section) { return false }
    this.section = this.section === 'roles' || this.section === 'report' ? '' : 'roles'
    return true
  }

  submit(action: string): void {
    if (!this.room.performAction) { this.dialog = 'error'; return }
    this.dialog = 'progress'
    this.room.performAction(action, action === 'report' ? this.report : undefined).then(() => {
      this.dialog = ''
      if (action === 'block') { this.blocked = !this.blocked }
      if (action === 'admin') { this.admin = this.selected }
      if (action === 'owner') { this.owner = this.selected }
      if (action === 'moderator') { this.moderator = this.selected }
      if (action === 'member' || action === 'demote') {
        this.role = action === 'member' ? 'member' : 'moderator'
        this.section = ''
      }
      if (action === 'report') { this.report = '' }
      if (action === 'admin' || action === 'owner' || action === 'moderator' || action === 'report') { this.back() }
    }).catch((error: Error) => {
      console.error(`Room action failed: ${error.message}`)
      this.dialog = 'error'
    })
  }
}
