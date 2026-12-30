import { MatrixUser } from '../../components/MatrixUserRow/MatrixUserRowModels'
import { AvatarData } from '../../components/Avatar/AvatarModels'

export interface SettingsSnapshot {
  name: string
  userId: string
  avatarUrl?: string
  version?: string
  otherSessions?: MatrixUser[]
  blockedUsers?: MatrixUser[]
  multiAccount?: boolean
  showStatus?: boolean
  linkDevice?: boolean
  accountUrl?: string
  backup?: boolean
  badge?: boolean
  report?: boolean
  deactivate?: boolean
  developer?: boolean
  status?: string
  emoji?: string
}

export interface SettingsService {
  load(): Promise<SettingsSnapshot>
  updateName(name: string): Promise<void>
  updateAvatar(uri: string): Promise<void>
  perform(kind: string, payload?: SettingsActionPayload): Promise<void>
  switchSession(userId: string): Promise<SettingsSnapshot>
}

export interface SettingsActionPayload {
  name?: string
  avatarUrl?: string
  emoji?: string
  text?: string
  userId?: string
  labs?: boolean[]
  force?: boolean
}

@ObservedV2
export class SettingsPageViewModel {
  @Trace name: string = ''
  @Trace userId: string = ''
  @Trace avatarUrl: string = ''
  @Trace draft: string = ''
  @Trace draftAvatar: string = ''
  @Trace canChangeAvatar: boolean = true
  @Trace canChangeName: boolean = true
  @Trace version: string = ''
  @Trace otherSessions: MatrixUser[] = []
  @Trace blockedUsers: MatrixUser[] = []
  @Trace multiAccount: boolean = false
  @Trace showStatus: boolean = false
  @Trace linkDevice: boolean = false
  @Trace accountUrl: string = ''
  @Trace backup: boolean = false
  @Trace badge: boolean = false
  @Trace report: boolean = true
  @Trace deactivate: boolean = false
  @Trace showAnalytics: boolean = true
  @Trace showLabs: boolean = true
  @Trace developer: boolean = false
  @Trace allowBlack: boolean = false
  @Trace mediaLoaded: boolean = false
  @Trace analytics: boolean = false
  @Trace presence: boolean = true
  @Trace hideInvite: boolean = false
  @Trace preview: number = 1
  @Trace legacyCompression: boolean = false
  @Trace compressImage: boolean = true
  @Trace videoQuality: string = 'STANDARD'
  @Trace labs: boolean[] = [false, false, false]
  @Trace labsChanged: boolean = false
  @Trace status: string = ''
  @Trace emoji: string = ''
  @Trace inCall: boolean = false
  @Trace custom: string = ''
  @Trace customEmoji: string = ''
  @Trace action: string = ''
  private service?: SettingsService
  private count: number = 0
  private lastClick: number = 0

  setService(service: SettingsService): void {
    this.service = service
    this.refresh()
  }
  private apply(snapshot: SettingsSnapshot): void {
    this.name = snapshot.name
    this.userId = snapshot.userId
    this.avatarUrl = snapshot.avatarUrl ?? ''
    this.version = snapshot.version ?? ''
    this.otherSessions = snapshot.otherSessions ?? []
    this.blockedUsers = snapshot.blockedUsers ?? []
    this.multiAccount = snapshot.multiAccount ?? false
    this.showStatus = snapshot.showStatus ?? false
    this.linkDevice = snapshot.linkDevice ?? false
    this.accountUrl = snapshot.accountUrl ?? ''
    this.backup = snapshot.backup ?? false
    this.badge = snapshot.badge ?? false
    this.report = snapshot.report ?? true
    this.deactivate = snapshot.deactivate ?? false
    this.developer = snapshot.developer ?? false
    this.status = snapshot.status ?? ''
    this.emoji = snapshot.emoji ?? ''
  }
  async refresh(): Promise<void> {
    if (!this.service) return
    try { this.apply(await this.service.load()) }
    catch (error) { console.error('Settings load failed: ' + String(error)) }
  }

  avatar(edit: boolean = false): AvatarData {
    return { id: this.userId, name: edit ? this.draft : this.name, url: edit ? this.draftAvatar : this.avatarUrl, size: edit ? 80 : 52 }
  }

  unlock(): void {
    const now = Date.now()
    this.count = now - this.lastClick > 1000 ? 1 : this.count + 1
    this.lastClick = now
    if (this.count >= 7) { this.developer = true }
  }

  async switchSession(user: MatrixUser): Promise<void> {
    if (user.userId === this.userId) return
    try {
      if (!this.service) throw new Error('Session service unavailable')
      this.apply(await this.service.switchSession(user.userId))
    } catch (error) { console.error('Account switch failed: ' + String(error)) }
  }

  edit(): void {
    this.draft = this.name
    this.draftAvatar = this.avatarUrl
  }

  dirty(): boolean {
    return this.name !== this.draft || this.avatarUrl !== this.draftAvatar
  }

  toggleLab(index: number): void {
    this.labs = this.labs.map((item: boolean, i: number) => index === i ? !item : item)
    this.labsChanged = true
  }

  async run(kind: string, success: () => void, force: boolean = false, payload?: SettingsActionPayload): Promise<void> {
    this.action = kind
    try {
      if (!this.service) throw new Error('Settings service unavailable')
      if (kind === 'save') {
        if (!this.draft.trim()) throw new Error('Display name is empty')
        let firstError: Error | undefined
        if (this.draft.trim() !== this.name.trim()) {
          try { await this.service.updateName(this.draft) }
          catch (error) { firstError = new Error(String(error)) }
        }
        if (this.draftAvatar.trim() !== this.avatarUrl.trim()) {
          try { await this.service.updateAvatar(this.draftAvatar) }
          catch (error) { if (!firstError) firstError = new Error(String(error)) }
        }
        if (firstError) throw firstError
      } else {
        await this.service.perform(kind, payload ?? { force: force })
      }
      this.action = ''
      success()
    } catch (error) {
      this.action = kind + 'Failed'
      console.error('Settings ' + kind + ' failed: ' + String(error))
    }
  }
}
