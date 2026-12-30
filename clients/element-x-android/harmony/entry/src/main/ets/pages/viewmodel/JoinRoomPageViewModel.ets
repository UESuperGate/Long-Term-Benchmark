import { JoinContent, JoinStatus, JoinRoomPreview } from '../model/JoinRoomPage/JoinRoomModels'

export interface JoinRoomStateSnapshot {
  content: JoinContent
  status: JoinStatus
  preview: JoinRoomPreview
  hideInviteAvatars: boolean
  canReportRoom: boolean
}

export interface JoinRoomParams {
  roomIdOrAlias?: string
  roomId?: string
  serverNames?: string[]
}

export interface JoinRoomService {
  preview(roomIdOrAlias: string, serverNames: string[]): Promise<JoinRoomStateSnapshot>
  join(roomIdOrAlias: string, serverNames: string[]): Promise<string>
  knock(roomIdOrAlias: string, message: string, serverNames: string[]): Promise<void>
  cancelKnock(roomId: string): Promise<void>
  forget(roomId: string): Promise<void>
  accept(roomId: string): Promise<string>
  decline(roomId: string, blockUser: boolean): Promise<void>
  markInviteSeen(roomId: string): Promise<void>
}

@ObservedV2
export class JoinRoomPageViewModel {
  service?: JoinRoomService
  @Trace content: JoinContent = 'loading'
  @Trace status: JoinStatus = 'none'
  @Trace roomIdOrAlias: string = ''
  @Trace serverNames: string[] = []
  @Trace knockMessage: string = ''
  @Trace preview: JoinRoomPreview = { roomId: '', isSpace: false, isPublicSpace: false }
  @Trace showRetry: boolean = false
  @Trace showCancelKnock: boolean = false
  @Trace showDecline: boolean = false
  @Trace declineAndBlock: boolean = false
  @Trace showActionError: boolean = false
  @Trace actionError: string = ''
  @Trace actionInProgress: boolean = false
  @Trace hideInviteAvatars: boolean = false
  @Trace canReportRoom: boolean = false
  @Trace completedRoomId: string = ''
  @Trace closeRequested: boolean = false

  load(params?: JoinRoomParams): void {
    this.roomIdOrAlias = params?.roomIdOrAlias ?? params?.roomId ?? ''
    this.serverNames = params?.serverNames ?? []
  }
  async refresh(): Promise<void> {
    if (!this.roomIdOrAlias || !this.service) { this.content = 'failure'; this.showRetry = true; return }
    this.content = 'loading'
    try {
      const state = await this.service.preview(this.roomIdOrAlias, this.serverNames)
      this.content = state.content
      this.status = state.status
      this.preview = state.preview
      this.hideInviteAvatars = state.hideInviteAvatars
      this.canReportRoom = state.canReportRoom
      this.showRetry = false
      if (state.status === 'invited') await this.service.markInviteSeen(state.preview.roomId)
    } catch (e) { this.content = 'failure'; this.showRetry = true; this.actionError = String(e) }
  }
  setKnockMessage(value: string): void { this.knockMessage = value.slice(0, 500) }
  requestDecline(block: boolean): void { this.declineAndBlock = block; this.showDecline = true }
  dismissDecline(): void { this.showDecline = false }
  requestCancelKnock(): void { this.showCancelKnock = true }
  dismissCancelKnock(): void { this.showCancelKnock = false }
  async retry(): Promise<void> { this.showRetry = false; await this.refresh() }
  clearAction(): void { this.showActionError = false; this.actionInProgress = false; this.actionError = '' }
  private failure(e: Error): void { this.actionError = String(e); this.showActionError = true }
  async join(): Promise<void> {
    if (this.actionInProgress) return
    this.actionInProgress = true
    try {
      if (!this.service) throw new Error('Join room service unavailable')
      this.completedRoomId = await this.service.join(this.roomIdOrAlias, this.serverNames)
    } catch (e) {
      if (String(e).includes('M_FORBIDDEN')) this.status = 'unauthorized'
      else this.failure(e as Error)
    } finally { this.actionInProgress = false }
  }
  async knock(): Promise<void> {
    if (this.actionInProgress) return
    this.actionInProgress = true
    try {
      if (!this.service) throw new Error('Knock service unavailable')
      await this.service.knock(this.roomIdOrAlias, this.knockMessage, this.serverNames)
      this.status = 'knocked'
    } catch (e) { this.failure(e as Error) }
    finally { this.actionInProgress = false }
  }
  async cancelKnock(): Promise<void> {
    this.showCancelKnock = false
    this.actionInProgress = true
    try {
      if (!this.service) throw new Error('Cancel knock service unavailable')
      await this.service.cancelKnock(this.preview.roomId)
      this.status = 'canKnock'
    } catch (e) { this.failure(e as Error) }
    finally { this.actionInProgress = false }
  }
  async forget(): Promise<void> {
    this.actionInProgress = true
    try {
      if (!this.service) throw new Error('Forget room service unavailable')
      await this.service.forget(this.preview.roomId)
      this.closeRequested = true
    } catch (e) { this.failure(e as Error) }
    finally { this.actionInProgress = false }
  }
  async accept(): Promise<void> {
    this.actionInProgress = true
    try {
      if (!this.service) throw new Error('Accept invitation service unavailable')
      this.completedRoomId = await this.service.accept(this.preview.roomId)
    } catch (e) { this.failure(e as Error) }
    finally { this.actionInProgress = false }
  }
  async decline(): Promise<void> {
    this.showDecline = false
    this.actionInProgress = true
    try {
      if (!this.service) throw new Error('Decline invitation service unavailable')
      await this.service.decline(this.preview.roomId, this.declineAndBlock && this.canReportRoom)
      this.closeRequested = true
    } catch (e) { this.failure(e as Error) }
    finally { this.actionInProgress = false }
  }
}
