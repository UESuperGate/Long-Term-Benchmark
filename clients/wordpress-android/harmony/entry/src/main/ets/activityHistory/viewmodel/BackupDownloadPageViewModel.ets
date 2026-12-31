export interface BackupDownloadParams {
  activityId?: string
  publishedDate?: string
  publishedTime?: string
  rewindId?: string
  downloadId?: number
  url?: string
  step?: string
  progress?: number
}

@ObservedV2
export class BackupDownloadPageViewModel {
  // TODO(data-layer): Resolve the activity and available backup items from the site repository.
  @Trace step: string = 'details'
  @Trace selected: boolean[] = [true, true, true, true, true, true]
  @Trace publishedDate: string = ''
  @Trace publishedTime: string = ''
  @Trace progress: number = 0
  @Trace notice: boolean = false
  rewindId: string = ''
  downloadId: number = 0
  url: string = ''

  init(params: BackupDownloadParams): void {
    this.publishedDate = params.publishedDate ?? ''
    this.publishedTime = params.publishedTime ?? ''
    this.rewindId = params.rewindId ?? ''
    this.downloadId = params.downloadId ?? 0
    this.url = params.url ?? ''
    this.progress = params.progress ?? 0
    if (params.step === 'progress' || params.step === 'complete' || params.step === 'error' || params.step === 'remoteError') {
      this.step = params.step
    }
  }

  toggle(index: number, checked: boolean): void {
    const next = this.selected.slice()
    next[index] = checked
    this.selected = next
  }

  anySelected(): boolean { return this.selected.some((value: boolean) => value) }
  createDownload(): void {
    // TODO(data-layer): Submit the six selected backup types and observe the resulting request.
    this.notice = true
  }
}
