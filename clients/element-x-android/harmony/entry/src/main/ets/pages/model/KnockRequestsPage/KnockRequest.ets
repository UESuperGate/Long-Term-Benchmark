export interface KnockRequest {
  userId: string
  displayName?: string
  avatarUrl?: string
  formattedDate?: string
  reason?: string
}

export interface KnockRequestsPageParams {
  state?: 'loading' | 'success' | 'failure'
  requests?: KnockRequest[]
  canAccept?: boolean
  canDecline?: boolean
  canBan?: boolean
  performAction?: (action: 'accept' | 'decline' | 'ban' | 'acceptAll', userIds: string[]) => Promise<void>
}
