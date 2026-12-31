export type GiftFlowRecipientListEntryKind = 'header' | 'recipient'

export interface GiftFlowRecipientListEntry {
  key: string
  kind: GiftFlowRecipientListEntryKind
  headerString?: Resource
  recipientId?: string
  name?: string
  isStory?: boolean
}