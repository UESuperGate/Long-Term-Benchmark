export interface StoryRecipientMock {
  id: string
  name: string
  selected: boolean
}

@ObservedV2
export class StoriesMultiselectForwardPageViewModel {
  @Trace recipients: StoryRecipientMock[] = [
    { id: '1', name: 'My Story', selected: false },
    { id: '2', name: 'Alice', selected: true },
    { id: '3', name: 'Team Group', selected: false }
  ]
  @Trace showSearch: boolean = false
  @Trace query: string = ''

  selectedCount(): number {
    return this.recipients.filter((r) => r.selected).length
  }

  toggleRecipient(id: string): void {
    this.recipients = this.recipients.map((r) =>
      r.id === id ? { id: r.id, name: r.name, selected: !r.selected } : r)
  }
}