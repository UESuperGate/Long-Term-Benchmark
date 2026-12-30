import { KnockRequest, KnockRequestsPageParams } from '../model/KnockRequestsPage/KnockRequest'

export type KnockAction = 'none' | 'accept' | 'decline' | 'ban' | 'acceptAll'
export type KnockActionState = 'idle' | 'confirm' | 'progress' | 'error'

@ObservedV2
export class KnockRequestsPageViewModel {
  @Trace state: 'loading' | 'success' | 'failure' = 'loading'
  @Trace requests: KnockRequest[] = []
  @Trace canAccept: boolean = false
  @Trace canDecline: boolean = false
  @Trace canBan: boolean = false
  @Trace action: KnockAction = 'none'
  @Trace actionState: KnockActionState = 'idle'
  @Trace target?: KnockRequest
  @Trace expandedIds: string[] = []
  private performAction?: (action: 'accept' | 'decline' | 'ban' | 'acceptAll', userIds: string[]) => Promise<void>

  load(params?: KnockRequestsPageParams): void {
    this.state = params?.state ?? 'loading'
    // TODO(data-layer): subscribe to joined room knock requests and permissions.
    this.requests = params?.requests ?? []
    this.canAccept = params?.canAccept ?? false
    this.canDecline = params?.canDecline ?? false
    this.canBan = params?.canBan ?? false
    this.performAction = params?.performAction
  }
  canAcceptAll(): boolean { return this.canAccept && this.state === 'success' && this.requests.length > 1 }
  expanded(userId: string): boolean { return this.expandedIds.includes(userId) }
  toggleReason(userId: string): void {
    this.expandedIds = this.expanded(userId) ? this.expandedIds.filter((id: string) => id !== userId) :
      [...this.expandedIds, userId]
  }
  begin(action: KnockAction, target?: KnockRequest): void {
    if ((action === 'accept' && !this.canAccept) || (action === 'acceptAll' && !this.canAcceptAll()) ||
      (action === 'decline' && !this.canDecline) || (action === 'ban' && !this.canBan)) return
    this.action = action
    this.target = target
    this.actionState = action === 'accept' ? 'progress' : 'confirm'
    if (action === 'accept') { this.perform() }
  }
  confirm(): void { this.actionState = 'progress'; this.perform() }
  perform(): void {
    const action = this.action
    const userIds = action === 'acceptAll' ? this.requests.map((request: KnockRequest) => request.userId) :
      this.target ? [this.target.userId] : []
    if (action === 'none' || !userIds.length || !this.performAction) { this.actionState = 'error'; return }
    this.performAction(action, userIds).then(() => {
      this.requests = this.requests.filter((request: KnockRequest) => !userIds.includes(request.userId))
      this.reset()
    }).catch((error: Error) => {
      console.error(`Knock request action failed: ${error.message}`)
      this.actionState = 'error'
    })
  }
  reset(): void { this.action = 'none'; this.actionState = 'idle'; this.target = undefined }
  retry(): void { this.actionState = 'progress'; this.perform() }
}
