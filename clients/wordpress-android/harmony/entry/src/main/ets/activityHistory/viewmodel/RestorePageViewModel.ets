export interface RestorePageParams {
  key_restore_activity_id_key?: string
  activityId?: string
  rewindId?: string
  restoreId?: number
  siteUrl?: string
  siteSettingsUrl?: string
  publishedDate?: string
  publishedTime?: string
  awaitingCredentials?: boolean
  step?: string
  progress?: number
}

@ObservedV2
export class RestorePageViewModel {
  // TODO(data-layer): Load the activity, available items, credentials and restore status for the selected site.
  @Trace step: string = 'details'
  @Trace selected: boolean[] = [true, true, true, true, true, true]
  @Trace awaitingCredentials: boolean = false
  @Trace publishedDate: string = ''
  @Trace publishedTime: string = ''
  @Trace progress: number = 0
  @Trace indeterminate: boolean = true
  siteUrl: string = ''
  siteSettingsUrl: string = ''
  activityId: string = ''
  rewindId: string = ''
  restoreId: number = 0

  init(params: RestorePageParams): void {
    this.activityId = params.key_restore_activity_id_key ?? params.activityId ?? ''
    this.rewindId = params.rewindId ?? ''
    this.restoreId = params.restoreId ?? 0
    this.siteUrl = params.siteUrl ?? ''
    this.siteSettingsUrl = params.siteSettingsUrl ?? ''
    this.publishedDate = params.publishedDate ?? ''
    this.publishedTime = params.publishedTime ?? ''
    this.awaitingCredentials = params.awaitingCredentials ?? false
    this.progress = params.progress ?? 0
    this.indeterminate = this.progress <= 0
    if (params.step === 'warning' || params.step === 'progress' || params.step === 'complete' ||
      params.step === 'error' || params.step === 'remoteError') this.step = params.step
  }

  toggle(index: number, value: boolean): void {
    const next = this.selected.slice()
    next[index] = value
    this.selected = next
  }

  start(): void {
    if (this.awaitingCredentials || !this.selected.some((value: boolean) => value)) return
    this.step = this.rewindId.length > 0 ? 'warning' : 'error'
  }

  confirm(): void {
    if (!this.rewindId) { this.step = 'error'; return }
    // TODO(data-layer): Submit selected types and observe restore ID and status; do not fabricate success.
    this.progress = 0
    this.indeterminate = true
    this.step = 'progress'
  }
}
