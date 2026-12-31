import {
  GiftFlowRecipientListEntry,
  GiftFlowRecipientListEntryKind
} from '../model/GiftFlowRecipientSelectionPage/GiftFlowRecipientListEntry'

interface MockRecipient {
  id: string
  name: string
  isStory: boolean
}

// GiftFlowRecipientSelectionFragment.kt:49-70 — Recents (empty query) + Individuals (PUSH, no self).
@ObservedV2
export class GiftFlowRecipientSelectionPageViewModel {
  @Trace query: string = ''
  @Trace usePhoneKeyboard: boolean = false

  // TODO(data-layer) ContactSearchPagedDataSourceRepository + GiftFlowViewModel.setSelectedContact.
  private readonly mockRecents: MockRecipient[] = [
    { id: 'recent-1', name: 'Alice Chen', isStory: false },
    { id: 'recent-2', name: 'Dev Team', isStory: false }
  ]

  private readonly mockContacts: MockRecipient[] = [
    { id: 'contact-1', name: 'Bob Martinez', isStory: false },
    { id: 'contact-2', name: 'Carol Wu', isStory: true },
    { id: 'contact-3', name: 'Daniel Park', isStory: false }
  ]

  setQuery(value: string): void {
    this.query = value
  }

  toggleKeyboard(): void {
    this.usePhoneKeyboard = !this.usePhoneKeyboard
  }

  listEntries(): GiftFlowRecipientListEntry[] {
    const normalized: string = this.query.trim().toLowerCase()
    const matches = (recipient: MockRecipient): boolean =>
      normalized.length === 0 || recipient.name.toLowerCase().includes(normalized)

    const entries: GiftFlowRecipientListEntry[] = []
    if (normalized.length === 0) {
      const recentMatches: MockRecipient[] = this.mockRecents.filter(matches)
      if (recentMatches.length > 0) {
        entries.push(this.headerEntry('recents', $r('app.string.ContactsCursorLoader_recent_chats')))
        recentMatches.forEach((recipient: MockRecipient) => {
          entries.push(this.recipientEntry(`recent:${recipient.id}`, recipient))
        })
      }
    }

    const contactMatches: MockRecipient[] = this.mockContacts.filter(matches)
    if (contactMatches.length > 0) {
      entries.push(this.headerEntry('contacts', $r('app.string.ContactsCursorLoader_contacts')))
      contactMatches.forEach((recipient: MockRecipient) => {
        entries.push(this.recipientEntry(`contact:${recipient.id}`, recipient))
      })
    }
    return entries
  }

  private headerEntry(keySuffix: string, headerString: Resource): GiftFlowRecipientListEntry {
    return {
      key: `header:${keySuffix}`,
      kind: 'header' as GiftFlowRecipientListEntryKind,
      headerString: headerString
    }
  }

  private recipientEntry(key: string, recipient: MockRecipient): GiftFlowRecipientListEntry {
    return {
      key: key,
      kind: 'recipient' as GiftFlowRecipientListEntryKind,
      recipientId: recipient.id,
      name: recipient.name,
      isStory: recipient.isStory
    }
  }

  recipientSelectable(recipientId: string): boolean {
    // TODO(data-layer) ContactSearchError and group admin rules.
    return recipientId !== 'contact-blocked'
  }
}