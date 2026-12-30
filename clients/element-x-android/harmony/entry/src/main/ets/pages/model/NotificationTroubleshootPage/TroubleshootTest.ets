export interface TroubleshootTest {
  id: string
  name: string
  description: string
  status: string
  visible?: boolean
  hasQuickFix?: boolean
  isCritical?: boolean
  quickFixButtonString?: string
}

export interface NotificationTroubleshootParams {
  tests?: TroubleshootTest[]
  mainState?: string
}
