import { TroubleshootTest, NotificationTroubleshootParams } from '../model/NotificationTroubleshootPage/TroubleshootTest'

export interface NotificationTroubleshootService {
  relevantTests(): Promise<TroubleshootTest[]>
  runTest(id: string): Promise<TroubleshootTest>
  quickFix(id: string): Promise<void>
}

function withStatus(test: TroubleshootTest, status: string): TroubleshootTest {
  return {
    id: test.id, name: test.name, description: test.description, status: status,
    visible: test.visible, hasQuickFix: test.hasQuickFix, isCritical: test.isCritical,
    quickFixButtonString: test.quickFixButtonString
  }
}

@ObservedV2
export class NotificationTroubleshootPageViewModel {
  service?: NotificationTroubleshootService
  @Trace mainState: string = 'uninitialized'
  @Trace tests: TroubleshootTest[] = []
  @Trace error: string = ''

  load(params: NotificationTroubleshootParams): void {
    this.tests = params.tests ?? []
    this.mainState = params.mainState ?? 'uninitialized'
  }
  async initialize(): Promise<void> {
    if (!this.service) return
    try { this.tests = await this.service.relevantTests(); this.computeMainState() }
    catch (e) { this.error = String(e); this.mainState = 'failure' }
  }
  hasFailedTests(): boolean {
    return this.tests.some((test: TroubleshootTest) => test.status === 'failure')
  }
  private update(test: TroubleshootTest): void {
    this.tests = this.tests.map((item: TroubleshootTest) => item.id === test.id ? test : item)
    this.computeMainState()
  }
  private computeMainState(): void {
    if (this.tests.every((item: TroubleshootTest) => item.status === 'idle')) this.mainState = 'uninitialized'
    else if (this.tests.some((item: TroubleshootTest) => item.status === 'inProgress')) this.mainState = 'loading'
    else if (this.tests.some((item: TroubleshootTest) => item.status === 'waitingForUser')) this.mainState = 'confirming'
    else if (this.tests.some((item: TroubleshootTest) => item.status === 'failure' && item.isCritical !== false))
      this.mainState = 'failure'
    else this.mainState = 'success'
  }
  private async run(ids: string[]): Promise<void> {
    if (!this.service) { this.error = 'Notification diagnostics unavailable'; this.mainState = 'failure'; return }
    for (const id of ids) {
      const current = this.tests.find((item: TroubleshootTest) => item.id === id)
      if (!current) continue
      this.update(withStatus(current, 'inProgress'))
      try { this.update(await this.service.runTest(id)) }
      catch (e) { this.error = String(e); this.update(withStatus(current, 'failure')) }
    }
  }
  async startTests(): Promise<void> {
    if (!this.service) { this.error = 'Notification diagnostics unavailable'; this.mainState = 'failure'; return }
    try {
      this.tests = (await this.service.relevantTests()).map((item: TroubleshootTest) => withStatus(item, 'idle'))
      await this.run(this.tests.map((item: TroubleshootTest) => item.id))
    } catch (e) { this.error = String(e); this.mainState = 'failure' }
  }
  async retryFailedTests(): Promise<void> {
    const ids = this.tests.filter((item: TroubleshootTest) => item.status === 'failure')
      .map((item: TroubleshootTest) => item.id)
    if (ids.length) await this.run(ids)
  }
  async quickFix(testId: string): Promise<void> {
    const test = this.tests.find((item: TroubleshootTest) => item.id === testId)
    if (!test || test.status !== 'failure' || !test.hasQuickFix) return
    try {
      if (!this.service) throw new Error('Notification quick fix unavailable')
      await this.service.quickFix(testId)
      await this.run([testId])
    } catch (e) { this.error = String(e); this.update(withStatus(test, 'failure')) }
  }
}
