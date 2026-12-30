export interface MessageActionItem {
  id: string
  title: Resource
  icon: Resource
  destructive?: boolean
}

export interface MessageActionTarget {
  eventOrTransactionId: string
  senderId: string
  senderName?: string
  senderAvatarUrl?: string
  sentTimeFull: string
  body: string
  messageShield?: string
  verifiedUserSendFailure?: string
  displayEmojiReactions: boolean
  recentEmojis: string[]
  highlightedEmojis: string[]
  actions: MessageActionItem[]
}
