// ShareActivity.kt:83-149, ShareViewModel.kt:29-70 and MultiselectForwardFragment.kt:175-261.
export interface SharePageRecipient {
  id: string
  name: string
  section: string
  isStory: boolean
}

export interface SharePageParams {
  action?: string
  text?: string
  streams?: string[]
  mimeType?: string
  directShareTarget?: string
  title?: string
  recipients?: SharePageRecipient[]
}

@ObservedV2
export class SharePageViewModel {
  @Trace loadState: string = 'Init'
  @Trace query: string = ''
  @Trace recipients: SharePageRecipient[] = []
  @Trace selectedIds: string[] = []
  @Trace sendPending: boolean = false
  @Trace showProgress: boolean = false
  @Trace payloadKind: string = ''
  @Trace draftText: string = ''
  @Trace mediaUris: string[] = []
  @Trace mimeType: string = ''
  @Trace directShareTarget: string = ''
  @Trace title: string = ''

  initialize(param: SharePageParams): void {
    const action: string = param.action ?? ''
    this.draftText = param.text ?? ''
    this.mediaUris = param.streams ?? []
    this.mimeType = param.mimeType ?? ''
    this.directShareTarget = param.directShareTarget ?? ''
    this.title = param.title ?? ''
    this.recipients = param.recipients ?? [] // TODO(data-layer) ContactSearchRepository.
    this.selectedIds = []
    this.loadState = 'Init'
    // Android accepts ACTION_SEND and ACTION_SEND_MULTIPLE with a text or stream extra.
    if ((action !== 'ACTION_SEND' && action !== 'ACTION_SEND_MULTIPLE') ||
      (this.draftText.length === 0 && this.mediaUris.length === 0)) {
      this.loadState = 'Failed'
      return
    }
    this.payloadKind = this.mediaUris.length > 0 ? 'media' : 'text'
    // TODO(data-layer) ShareRepository.resolve(UnresolvedShareData) can fail asynchronously.
    this.loadState = 'Loaded'
  }

  setQuery(value: string): void { this.query = value }

  visibleRecipients(): SharePageRecipient[] {
    const search: string = this.query.toLowerCase()
    return this.recipients.filter((recipient: SharePageRecipient) => recipient.name.toLowerCase().includes(search))
  }

  toggleRecipient(id: string): void {
    if (this.selectedIds.includes(id)) {
      this.selectedIds = this.selectedIds.filter((selected: string) => selected !== id)
    } else {
      this.selectedIds = [...this.selectedIds, id]
    }
  }

  selectedRecipients(): SharePageRecipient[] {
    return this.recipients.filter((recipient: SharePageRecipient) => this.selectedIds.includes(recipient.id))
  }

  selectedNames(): string {
    return this.selectedRecipients().map((recipient: SharePageRecipient) => recipient.name).join(', ')
  }

  hasStorySelection(): boolean {
    return this.selectedRecipients().some((recipient: SharePageRecipient) => recipient.isStory)
  }

  selectedCount(): number { return this.selectedIds.length }

  beginSend(): void {
    this.sendPending = true
    this.showProgress = true
    // TODO(data-layer) MultiShareSender.send and MultiShareDialogs.displayResultDialog.
  }

}
