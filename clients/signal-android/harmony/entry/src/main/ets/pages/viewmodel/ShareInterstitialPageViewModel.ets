// ShareInterstitialViewModel.java:23-71. Recipient resolution and sending await the migrated data layer.
@ObservedV2
export class ShareInterstitialPageViewModel {
  @Trace draftText: string = ''
  @Trace recipients: string[] = []
  @Trace previewUrl: string = ''
  @Trace previewDismissed: boolean = false
  @Trace sending: boolean = false

  initialize(draftText: string, recipients: string[]): void {
    this.draftText = draftText
    // TODO(data-layer) Resolve ContactSearchKey values via the recipient repository.
    this.recipients = recipients
    this.updatePreviewUrl()
  }

  setDraftText(value: string): void {
    this.draftText = value
    this.updatePreviewUrl()
  }

  private updatePreviewUrl(): void {
    const url = this.draftText.match(/https?:\/\/[^\s]+/)
    const next = url === null ? '' : url[0]
    if (next !== this.previewUrl) {
      this.previewUrl = next
      this.previewDismissed = false
    }
  }

  hidePreview(): void {
    this.previewDismissed = true
  }

  hasDraftText(): boolean {
    return this.draftText.length > 0
  }

  showPreview(): boolean {
    return this.previewUrl.length > 0 && !this.previewDismissed
  }

  previewSite(): string {
    const withoutScheme = this.previewUrl.replace(/^https?:\/\//, '')
    return withoutScheme.split('/')[0]
  }

  beginSending(): void {
    // TODO(data-layer) Call MultiShareSender and deliver the result to MultiShareDialogsDialog.
    this.sending = true
  }
}
