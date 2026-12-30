import { UserProfilePageParams } from '../model/UserProfilePage/UserProfileData'

export interface UserProfileService {
  getProfile(userId: string): Promise<UserProfilePageParams>
  setBlocked(userId: string, blocked: boolean): Promise<void>
  startDM(userId: string, createIfMissing: boolean): Promise<string | undefined>
}

@ObservedV2
export class UserProfilePageViewModel {
  @Trace userId: string = ''
  @Trace userName: string = ''
  @Trace avatarUrl: string = ''
  @Trace displayedStatus: string = ''
  @Trace isCurrentUser: boolean = false
  @Trace dmRoomId: string = ''
  @Trace canCall: boolean = false
  @Trace verificationState: string = 'UNKNOWN'
  @Trace isBlocked: boolean = false
  @Trace blockLoading: boolean = true
  @Trace blockError: boolean = false
  @Trace confirmation: string = ''
  @Trace startDmState: string = 'idle'
  @Trace snackbar: string = ''
  private service?: UserProfileService
  private lastBlockAction: string = ''

  setService(service: UserProfileService): void {
    this.service = service
    if (this.userId) this.refresh()
  }

  async refresh(): Promise<void> {
    if (!this.service || !this.userId) return
    this.blockLoading = true
    try {
      const profile = await this.service.getProfile(this.userId)
      this.userName = profile.userName ?? this.userName
      this.avatarUrl = profile.avatarUrl ?? this.avatarUrl
      this.displayedStatus = profile.displayedStatus ?? this.displayedStatus
      this.dmRoomId = profile.dmRoomId ?? ''
      this.canCall = profile.canCall ?? false
      this.isBlocked = profile.isBlocked ?? false
      this.blockError = false
    } catch (_) {
      this.blockError = true
    } finally {
      this.blockLoading = false
    }
  }

  load(params: UserProfilePageParams): void {
    this.userId = params.userId
    this.userName = params.userName ?? ''
    this.avatarUrl = params.avatarUrl ?? ''
    this.displayedStatus = params.displayedStatus ?? ''
    this.isCurrentUser = params.isCurrentUser ?? false
    this.dmRoomId = params.dmRoomId ?? ''
    this.canCall = params.canCall ?? false
    this.verificationState = params.verificationState ?? 'UNKNOWN'
    this.isBlocked = params.isBlocked ?? false
    this.blockLoading = !this.service
    if (this.service) this.refresh()
  }

  requestBlock(): void { this.confirmation = this.isBlocked ? 'unblock' : 'block' }
  dismissConfirmation(): void { this.confirmation = '' }
  async confirmBlock(): Promise<void> {
    const blocked = this.confirmation === 'block'
    this.lastBlockAction = this.confirmation
    this.confirmation = ''
    this.blockLoading = true
    try {
      if (!this.service) throw new Error('User service unavailable')
      await this.service.setBlocked(this.userId, blocked)
      this.isBlocked = blocked
      this.blockError = false
    } catch (_) {
      this.blockError = true
    } finally {
      this.blockLoading = false
    }
  }
  clearBlockError(): void { this.blockError = false }
  retryBlock(): void { this.blockError = false; this.confirmation = this.lastBlockAction; this.confirmBlock() }

  async startDm(createIfMissing: boolean = false): Promise<string | undefined> {
    if (this.dmRoomId) { this.startDmState = 'success'; return this.dmRoomId }
    this.startDmState = 'progress'
    try {
      if (!this.service) throw new Error('Direct message service unavailable')
      const roomId = await this.service.startDM(this.userId, createIfMissing)
      if (roomId) {
        this.dmRoomId = roomId
        this.startDmState = 'success'
      } else this.startDmState = 'confirm'
      return roomId
    } catch (_) { this.startDmState = 'error'; return undefined }
  }
  confirmDm(): Promise<string | undefined> { return this.startDm(true) }
  clearDm(): void { this.startDmState = 'idle' }
}
