export interface IncomingVerificationData {
  requestType: string
  step?: string
  deviceDisplayName?: string
  deviceId: string
  signInTime?: string
  userId?: string
  userName?: string
  avatarUrl?: string
  isWaiting?: boolean
  decimals?: number[]
  emojis?: number[]
}
