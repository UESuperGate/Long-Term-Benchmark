import { PushHistoryParams, PushHistoryRecord, PushResetState, PushSelection } from '../model/PushHistoryPage/PushHistoryModels'

export interface PushHistoryService {
  read(): Promise<PushHistoryParams>
  reset(): Promise<void>
}

@ObservedV2
export class PushHistoryPageViewModel {
  service?: PushHistoryService
  @Trace pushCounter: number = 0
  @Trace history: PushHistoryRecord[] = []
  @Trace currentSessionId: string = ''
  @Trace showOnlyErrors: boolean = false
  @Trace resetState: PushResetState = 'idle'
  @Trace accountMismatch: boolean = false
  @Trace error: string = ''

  load(params?: PushHistoryParams): void {
    this.pushCounter = params?.pushCounter ?? 0
    this.history = params?.history ?? []
    this.currentSessionId = params?.currentSessionId ?? ''
  }
  async refresh(): Promise<void> {
    if (!this.service) return
    try { this.load(await this.service.read()) }
    catch (e) { this.error = String(e) }
  }

  visibleItems(): PushHistoryRecord[] {
    return this.showOnlyErrors ? this.history.filter((item: PushHistoryRecord) => !item.hasBeenResolved) : this.history
  }

  toggleErrors(): void { this.showOnlyErrors = !this.showOnlyErrors }
  requestReset(): void { this.resetState = 'confirming' }
  async confirmReset(): Promise<void> {
    this.resetState = 'loading'
    try {
      if (!this.service) throw new Error('Push history service unavailable')
      await this.service.reset()
      await this.refresh()
      this.resetState = 'idle'
    } catch (e) { this.error = String(e); this.resetState = 'idle' }
  }
  clearDialog(): void {
    this.resetState = 'idle'
    this.accountMismatch = false
    this.error = ''
  }

  select(item: PushHistoryRecord): PushSelection {
    if (!item.sessionId || !item.roomId || !item.eventId) return 'none'
    if (item.sessionId !== this.currentSessionId) {
      this.accountMismatch = true
      return 'mismatch'
    }
    return 'navigate'
  }
}
