export interface SessionTarget {
  sessionId: string
  isTokenValid: boolean
  restored: boolean
  ftueComplete?: boolean
}

export interface IncomingLink {
  shareIntentData?: Object
  userId?: string
  roomIdOrAlias?: string
  eventId?: string
  threadId?: string
  viaParameters?: string[]
}

export interface CallTarget {
  sessionId: string
  roomId: string
  eventId?: string
  audioOnly: boolean
}

export interface RootAlert {
  kind: 'Error' | 'Crash' | 'Shake'
  title?: string
  body?: string
  dismiss?: () => void
}
