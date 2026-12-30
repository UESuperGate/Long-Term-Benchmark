import { PreviewAttachment, AttachmentsPreviewParams, VideoPresetEstimate } from '../model/AttachmentsPreviewPage/AttachmentPreviewModels'

export type PreviewSendState = 'idle' | 'processing' | 'ready' | 'uploading' | 'failure' | 'done'

@ObservedV2
export class AttachmentsPreviewPageViewModel {
  // TODO(data-layer) MessagesPage supplies the selected LocalMedia objects and upload policy.
  @Trace attachments: PreviewAttachment[] = []
  @Trace currentIndex: number = 0
  @Trace caption: string = ''
  @Trace sendState: PreviewSendState = 'idle'
  @Trace imageOptimized: boolean = true
  @Trace showOptimization: boolean = true
  @Trace selectedVideoPreset: string = 'STANDARD'
  @Trace videoPresets: VideoPresetEstimate[] = []
  @Trace maxUploadSizeText: string = ''
  @Trace videoSelectorOpen: boolean = false
  @Trace fileTooLarge: boolean = false
  @Trace imageEditError: boolean = false
  @Trace editorOpen: boolean = false
  @Trace rotation: number = 0
  @Trace flipX: boolean = false
  @Trace flipY: boolean = false
  @Trace applyingEdits: boolean = false
  @Trace pillVisible: boolean = true
  private pillTimer: number = -1
  private params?: AttachmentsPreviewParams

  load(params?: AttachmentsPreviewParams): void {
    this.params = params
    this.attachments = params?.attachments ?? []
    this.currentIndex = Math.max(0, Math.min(params?.currentIndex ?? 0, this.attachments.length - 1))
    this.caption = params?.caption ?? ''
    this.maxUploadSizeText = params?.maxUploadSizeText ?? ''
    this.videoPresets = params?.videoPresets ?? []
    this.showOptimization = this.attachments.length > 0
    this.fileTooLarge = this.attachments.some((item: PreviewAttachment) =>
      !item.localMedia.info.mimeType.startsWith('image/') &&
      !item.localMedia.info.mimeType.startsWith('video/') &&
      (params?.maxUploadSize ?? 0) > 0 && (item.localMedia.info.fileSize ?? 0) > (params?.maxUploadSize ?? 0))
  }

  current(): PreviewAttachment | undefined {
    return this.attachments[this.currentIndex]
  }

  mimeType(): string {
    return this.current()?.localMedia.info.mimeType ?? ''
  }

  canEditImage(): boolean {
    return this.mimeType().startsWith('image/')
  }

  canShowEditAction(): boolean {
    return this.canEditImage() && this.sendState !== 'uploading' && this.sendState !== 'done'
  }

  setCurrentIndex(index: number): void {
    this.currentIndex = index
    this.pillVisible = true
    if (this.pillTimer >= 0) clearTimeout(this.pillTimer)
    this.pillTimer = setTimeout(() => { this.pillVisible = false }, 2000)
  }

  toggleOptimization(): void { this.imageOptimized = !this.imageOptimized }
  openVideoSelector(): void { this.videoSelectorOpen = true }

  openEditor(): void {
    if (!this.canShowEditAction()) return
    this.editorOpen = true
  }
  closeEditor(): void { this.editorOpen = false }
  rotate(): void { this.rotation = (this.rotation + 270) % 360 }
  flipHorizontal(): void { this.flipX = !this.flipX }
  flipVertical(): void { this.flipY = !this.flipY }
  resetEdits(): void {
    this.rotation = 0
    this.flipX = false
    this.flipY = false
  }
  async applyEdits(): Promise<void> {
    if (!this.editorOpen) return
    if (this.rotation === 0 && !this.flipX && !this.flipY) {
      this.editorOpen = false
      return
    }
    const current = this.current()
    if (!current || !this.params?.exportImage) { this.imageEditError = true; return }
    this.applyingEdits = true
    try {
      const edited = await this.params.exportImage(current, this.rotation, this.flipX, this.flipY)
      const copy = this.attachments.slice()
      copy[this.currentIndex] = edited
      this.attachments = copy
      this.resetEdits()
      this.editorOpen = false
    } catch (error) {
      console.error(`Image export failed: ${String(error)}`)
      this.imageEditError = true
    } finally {
      this.applyingEdits = false
    }
  }
  async send(): Promise<boolean> {
    if (this.attachments.length === 0 || this.sendState === 'uploading' || this.sendState === 'done') return false
    if (this.fileTooLarge) return false
    if (!this.params?.sendMedia) { this.sendState = 'failure'; return false }
    this.sendState = 'processing'
    try {
      this.sendState = 'uploading'
      await this.params.sendMedia(this.attachments, this.caption, this.imageOptimized, this.selectedVideoPreset)
      this.sendState = 'done'
      return true
    } catch (error) {
      console.error(`Media send failed: ${String(error)}`)
      this.sendState = 'failure'
      return false
    }
  }
  cancelSend(): void {
    this.sendState = 'idle'
  }
  async retry(): Promise<boolean> { return this.send() }
  dispose(): void {
    if (this.pillTimer >= 0) clearTimeout(this.pillTimer)
    this.pillTimer = -1
  }
}
