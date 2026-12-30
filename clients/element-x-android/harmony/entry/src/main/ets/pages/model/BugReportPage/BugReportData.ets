export interface BugReportData {
  description?: string
  sendLogs?: boolean
  canContact?: boolean
  sendScreenshot?: boolean
  sendPushRules?: boolean
  ghIssueNumber?: number
  screenshotUri?: string
  hasCrashLogs?: boolean
  sending?: string
  sendingProgress?: number
  errorMessage?: string
}
