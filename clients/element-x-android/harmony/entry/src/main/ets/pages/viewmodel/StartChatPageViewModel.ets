import { MatrixUser } from '../../components/MatrixUserRow/MatrixUserRowModels'

export interface StartChatService {
  userId(): string
  recentDirectUsers(limit: number): Promise<MatrixUser[]>
  searchUsers(query: string): Promise<MatrixUser[]>
  startDM(userId: string, createIfMissing: boolean): Promise<string | undefined>
  resolveAddress(address: string): Promise<string | undefined>
}

@ObservedV2
export class StartChatPageViewModel {
  @Trace active: boolean = false
  @Trace query: string = ''
  @Trace loading: boolean = false
  @Trace results: MatrixUser[] = []
  @Trace recent: MatrixUser[] = []
  @Trace selected: MatrixUser = { userId: '' }
  @Trace confirming: boolean = false
  @Trace progress: boolean = false
  @Trace retry: boolean = false
  @Trace address: string = ''
  @Trace addressState: string = ''
  private searchTimer: number = -1
  private addressTimer: number = -1
  private generation: number = 0
  private addressGeneration: number = 0
  private service?: StartChatService
  @Trace inviteLink: string = ''

  async setService(service: StartChatService): Promise<void> {
    this.service = service
    this.inviteLink = 'https://matrix.to/#/' + service.userId()
    try { this.recent = (await service.recentDirectUsers(5)).slice(0, 5) } catch (_) { this.recent = [] }
  }

  search(value: string): void {
    clearTimeout(this.searchTimer)
    this.generation++
    const generation = this.generation
    this.query = value
    this.results = []
    const term = value.trim().toLowerCase()
    this.loading = term.length > 0
    if (!this.loading) { return }
    this.searchTimer = setTimeout(async () => {
      try {
        if (!this.service) throw new Error('User search unavailable')
        const users = await this.service.searchUsers(value.trim())
        if (generation === this.generation) this.results = users
      } catch (_) {
        if (generation === this.generation) this.results = []
      } finally {
        if (generation === this.generation) this.loading = false
      }
    }, 300)
  }

  async select(user: MatrixUser, open: (room: string) => void): Promise<void> {
    this.selected = user
    this.progress = true
    this.retry = false
    try {
      if (!this.service) throw new Error('Direct message service unavailable')
      const existing = await this.service.startDM(user.userId, false)
      if (existing) open(existing)
      else this.confirming = true
    } catch (_) {
      this.retry = true
    } finally {
      this.progress = false
    }
  }

  async start(open: (room: string) => void): Promise<void> {
    this.confirming = false
    this.retry = false
    this.progress = true
    try {
      if (!this.service) throw new Error('Direct message service unavailable')
      const room = await this.service.startDM(this.selected.userId, true)
      if (room) open(room)
      else this.retry = true
    } catch (_) {
      this.retry = true
    } finally {
      this.progress = false
    }
  }

  updateAddress(value: string, submit: boolean, open: (room: string) => void): void {
    clearTimeout(this.addressTimer)
    this.addressGeneration++
    const generation = this.addressGeneration
    this.address = value.trim()
    this.addressState = submit ? 'resolving' : ''
    if (!/^#[^:\s]+:\S+$/.test(this.address)) {
      this.addressState = submit ? 'invalid' : ''
      return
    }
    this.addressTimer = setTimeout(async () => {
      try {
        if (!this.service) throw new Error('Room alias service unavailable')
        const room = await this.service.resolveAddress(this.address)
        if (generation !== this.addressGeneration) return
        this.addressState = room ? 'found' : 'missing'
        if (submit && room) open(room)
      } catch (_) {
        if (generation === this.addressGeneration) this.addressState = 'missing'
      }
    }, 300)
  }

  dispose(): void {
    clearTimeout(this.addressTimer)
    clearTimeout(this.searchTimer)
    this.generation++
    this.addressGeneration++
  }
}
