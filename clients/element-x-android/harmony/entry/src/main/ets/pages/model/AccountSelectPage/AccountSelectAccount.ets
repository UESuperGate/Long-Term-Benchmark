export interface AccountSelectAccount {
  userId: string
  displayName?: string
  avatarUrl?: string
}

export interface AccountSelectPageParams {
  currentSessionId?: string
  shareIntentData?: Object
  permalinkData?: Object
  accounts?: AccountSelectAccount[]
}
