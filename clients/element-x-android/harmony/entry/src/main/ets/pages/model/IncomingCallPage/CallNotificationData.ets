export interface CallNotificationData {
  sessionId: string
  roomId: string
  senderId: string
  senderName?: string
  avatarUrl?: string
  audioOnly: boolean
  expirationTimestamp?: number
}

export interface IncomingCallParams {
  EXTRA_NOTIFICATION_DATA?: CallNotificationData
}
