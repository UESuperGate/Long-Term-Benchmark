import { IncomingVerificationData } from '../model/IncomingVerificationPage/IncomingVerificationData'

export interface IncomingVerificationService {
  acknowledge(deviceId: string): Promise<void>
  accept(): Promise<void>
  approve(): Promise<void>
  decline(): Promise<void>
  cancel(): Promise<void>
  reset(): Promise<void>
  subscribe(onUpdate: (state: IncomingVerificationData) => void): () => void
}

@ObservedV2
export class IncomingVerificationPageViewModel {
  @Trace requestType: string = 'OtherSession'
  @Trace step: string = 'Initial'
  @Trace deviceDisplayName: string = ''
  @Trace deviceId: string = ''
  @Trace signInTime: string = ''
  @Trace userId: string = ''
  @Trace userName: string = ''
  @Trace avatarUrl: string = ''
  @Trace isWaiting: boolean = false
  @Trace decimals: number[] = []
  @Trace emojis: number[] = []
  private service?: IncomingVerificationService
  private unsubscribe?: () => void

  async load(data: IncomingVerificationData, service?: IncomingVerificationService): Promise<void> {
    this.service = service
    this.requestType = data.requestType
    this.step = 'Initial'
    this.deviceDisplayName = data.deviceDisplayName ?? ''
    this.deviceId = data.deviceId
    this.signInTime = data.signInTime ?? ''
    this.userId = data.userId ?? ''
    this.userName = data.userName ?? ''
    this.avatarUrl = data.avatarUrl ?? ''
    if (!service) { this.step = 'Failed'; return }
    try {
      this.unsubscribe = service.subscribe((state: IncomingVerificationData) => {
        this.step = state.step ?? 'Failed'
        this.isWaiting = state.isWaiting ?? false
        this.decimals = state.decimals ?? []
        this.emojis = state.emojis ?? []
      })
      await service.acknowledge(data.deviceId)
    }
    catch (_error) { this.step = 'Failed'; this.isWaiting = false }
  }
  async start(): Promise<void> {
    if (!this.service || this.isWaiting || this.step !== 'Initial') return
    this.isWaiting = true
    try { await this.service.accept() }
    catch (_error) { this.step = 'Failed'; this.isWaiting = false }
  }
  async confirm(): Promise<void> {
    if (!this.service || this.isWaiting || this.step !== 'Verifying') return
    this.isWaiting = true
    try { await this.service.approve() }
    catch (_error) { this.step = 'Failed'; this.isWaiting = false }
  }
  async decline(): Promise<void> {
    if (!this.service || this.isWaiting || this.step !== 'Verifying') return
    this.isWaiting = true
    try { await this.service.decline() }
    catch (_error) { this.step = 'Failed'; this.isWaiting = false }
  }
  async cancel(): Promise<void> {
    if (!this.service || !this.isWaiting) return
    this.isWaiting = true
    try { await this.service.cancel() }
    catch (_error) { this.step = 'Failed'; this.isWaiting = false }
  }
  async dispose(): Promise<void> {
    this.unsubscribe?.()
    this.unsubscribe = undefined
    try { await this.service?.reset() }
    catch (_error) { /* The flow is leaving; the session service owns final cleanup. */ }
  }
}
