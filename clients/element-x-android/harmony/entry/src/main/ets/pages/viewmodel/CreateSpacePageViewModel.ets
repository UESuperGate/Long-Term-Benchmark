import { MatrixUser } from '../../components/SelectedUsersRowList/SelectedUsersRowListModels'

export interface CreateSpaceConfig {
  name: string
  topic?: string
  isPublic: boolean
  isSpace: boolean
  address?: string
  avatarUrl?: string
}

export interface CreateSpaceService {
  homeserverName(): string
  isAliasAvailable(address: string): Promise<boolean>
  uploadAvatar(uri: string): Promise<string>
  createSpace(config: CreateSpaceConfig): Promise<string>
  inviteUsers(roomId: string, userIds: string[]): Promise<void>
}

@ObservedV2
export class CreateSpacePageViewModel {
  @Trace name: string = ''
  @Trace topic: string = ''
  @Trace isPublic: boolean = false
  @Trace address: string = ''
  @Trace avatarUri: string = ''
  @Trace inviting: boolean = false
  @Trace pending: boolean = false
  @Trace failed: boolean = false
  @Trace query: string = ''
  @Trace selected: MatrixUser[] = []
  @Trace addressChecked: boolean = false
  @Trace addressAvailable: boolean = false
  private edited: boolean = false
  private timer: number = -1
  private generation: number = 0
  private service?: CreateSpaceService
  @Trace server: string = ''
  @Trace roomId: string = ''
  private directory: MatrixUser[] = []

  setService(service: CreateSpaceService): void {
    this.service = service
    this.server = service.homeserverName()
    this.checkAddress()
  }
  setDirectory(users: MatrixUser[]): void { this.directory = users.slice() }

  changeName(value: string): void {
    this.name = value
    if (this.isPublic && (!this.edited || !value)) {
      this.selectAccess(true)
    }
  }

  selectAccess(isPublic: boolean): void {
    this.isPublic = isPublic
    this.edited = false
    this.address = isPublic ? this.name.trim().toLowerCase().replace(/\s+/g, '-').replace(/[:#]/g, '') : ''
    this.checkAddress()
  }

  changeAddress(value: string): void {
    this.edited = true
    this.address = value.toLowerCase()
    this.checkAddress()
  }

  addressError(): Resource | undefined {
    if (/[\s:#]/.test(this.address)) {
      return $r('app.string.error_room_address_invalid_symbols')
    }
    if (this.addressChecked && !this.addressAvailable) {
      return $r('app.string.error_room_address_already_exists')
    }
    return undefined
  }

  valid(): boolean {
    return this.name.trim().length > 0 && (!this.isPublic || (!!this.address && this.addressChecked && this.addressAvailable && !this.addressError()))
  }

  results(): MatrixUser[] {
    const term = this.query.trim().toLowerCase()
    if (!term) {
      return []
    }
    const matches = this.directory.filter((user: MatrixUser) => user.userId.includes(term))
    if (!matches.length && /^@[^:\s]+:[^\s]+$/.test(term)) {
      matches.push({ userId: term })
    }
    return matches
  }

  checked(user: MatrixUser): boolean {
    return this.selected.some((entry: MatrixUser) => entry.userId === user.userId)
  }

  toggle(user: MatrixUser, checked: boolean): void {
    if (checked !== this.checked(user)) {
      this.selected = checked ? this.selected.concat([user]) :
        this.selected.filter((entry: MatrixUser) => entry.userId !== user.userId)
    }
  }

  private checkAddress(): void {
    clearTimeout(this.timer)
    this.generation++
    this.addressChecked = false
    this.addressAvailable = false
    if (!this.isPublic || !this.address || /[\s:#]/.test(this.address) || !this.service) return
    const address = this.address
    const generation = this.generation
    this.timer = setTimeout(async () => {
      try {
        const available = await this.service?.isAliasAvailable(address)
        if (generation === this.generation) {
          this.addressAvailable = available === true
          this.addressChecked = true
        }
      } catch (_) {
        if (generation === this.generation) this.addressChecked = false
      }
    }, 300)
  }

  async submit(onFinish: () => void): Promise<void> {
    if (this.pending || (!this.inviting && !this.valid())) {
      return
    }
    this.pending = true
    this.failed = false
    try {
      const service = this.service
      if (!service) throw new Error('Space creation service unavailable')
      if (this.inviting) {
        if (this.selected.length) await service.inviteUsers(this.roomId, this.selected.map((user: MatrixUser) => user.userId))
        onFinish()
      } else {
        const avatarUrl = this.avatarUri ? await service.uploadAvatar(this.avatarUri) : undefined
        const config: CreateSpaceConfig = { name: this.name.trim(), topic: this.topic || undefined,
          isPublic: this.isPublic, isSpace: true, address: this.isPublic ? this.address : undefined, avatarUrl: avatarUrl }
        this.roomId = await service.createSpace(config)
        this.inviting = true
      }
    } catch (_) {
      this.failed = true
    } finally {
      this.pending = false
    }
  }

  cancel(): void {
    clearTimeout(this.timer)
    this.pending = false
    this.failed = false
  }
}
