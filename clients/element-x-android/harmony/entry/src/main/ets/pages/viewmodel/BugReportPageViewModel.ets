import { BugReportData } from '../model/BugReportPage/BugReportData'

export interface BugReportForm {
  description: string
  sendLogs: boolean
  canContact: boolean
  sendScreenshot: boolean
  sendPushRules: boolean
  ghIssueNumber?: number
  screenshotUri: string
  hasCrashLogs: boolean
}

export interface BugReportService {
  submit(form: BugReportForm, onProgress: (percent: number) => void): Promise<void>
  clearTemporaryAttachments(): Promise<void>
  openLogs(): Promise<void>
}

@ObservedV2
export class BugReportPageViewModel {
  service?: BugReportService
  @Trace description: string = ''
  @Trace sendLogs: boolean = true
  @Trace canContact: boolean = false
  @Trace sendScreenshot: boolean = false
  @Trace sendPushRules: boolean = false
  @Trace ghIssueNumber: string = ''
  @Trace screenshotUri: string = ''
  @Trace hasCrashLogs: boolean = false
  @Trace sending: string = 'idle'
  @Trace sendingProgress: number = 0
  @Trace errorMessage: string = ''
  @Trace completed: boolean = false

  load(data: BugReportData): void {
    this.description = data.description ?? ''
    this.sendLogs = data.sendLogs ?? true
    this.canContact = data.canContact ?? false
    this.sendScreenshot = data.sendScreenshot ?? false
    this.sendPushRules = data.sendPushRules ?? false
    this.ghIssueNumber = data.ghIssueNumber?.toString() ?? ''
    this.screenshotUri = data.screenshotUri ?? ''
    this.hasCrashLogs = data.hasCrashLogs ?? false
    this.sending = data.sending ?? 'idle'
    this.sendingProgress = data.sendingProgress ?? 0
    this.errorMessage = data.errorMessage ?? ''
  }
  setIssue(value: string): void {
    if (value === '') { this.ghIssueNumber = ''; return }
    const number = Number(value)
    if (Number.isInteger(number) && number >= 1 && number <= 99999) this.ghIssueNumber = number.toString()
  }
  formEnabled(): boolean { return this.sending !== 'loading' }
  async openLogs(): Promise<void> {
    try {
      if (!this.service) throw new Error('Log viewer unavailable')
      await this.service.openLogs()
    } catch (e) { this.errorMessage = String(e); this.sending = 'error' }
  }
  async submit(): Promise<void> {
    if (!this.formEnabled()) return
    if (this.description.length < 10 && this.ghIssueNumber === '') {
      this.sending = 'error'
      this.errorMessage = 'descriptionTooShort'
      return
    }
    this.sending = 'loading'
    this.sendingProgress = 0
    try {
      if (!this.service) throw new Error('Bug report upload unavailable')
      await this.service.submit({ description: this.description, sendLogs: this.sendLogs,
        canContact: this.canContact, sendScreenshot: this.sendScreenshot && !!this.screenshotUri,
        sendPushRules: this.sendPushRules,
        ghIssueNumber: this.ghIssueNumber ? Number(this.ghIssueNumber) : undefined,
        screenshotUri: this.screenshotUri, hasCrashLogs: this.hasCrashLogs },
        (percent: number) => { this.sendingProgress = Math.max(0, Math.min(100, Math.trunc(percent))) })
      await this.service.clearTemporaryAttachments()
      this.sendingProgress = 100
      this.sending = 'success'
      this.completed = true
    } catch (e) { this.errorMessage = String(e); this.sending = 'error' }
  }
  clearError(): void { this.sending = 'idle'; this.sendingProgress = 0; this.errorMessage = '' }
}
