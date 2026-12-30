export interface PushHistoryRecord {
  pushDate: number
  formattedDate: string
  providerInfo: string
  sessionId?: string
  roomId?: string
  eventId?: string
  hasBeenResolved: boolean
  comment?: string
}

export interface PushHistoryParams {
  currentSessionId?: string
  pushCounter?: number
  history?: PushHistoryRecord[]
}

export type PushResetState = 'idle' | 'confirming' | 'loading'
export type PushSelection = 'none' | 'mismatch' | 'navigate'
