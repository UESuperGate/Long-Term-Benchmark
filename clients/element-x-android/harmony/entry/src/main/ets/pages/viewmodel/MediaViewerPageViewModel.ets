import { MediaViewerItem, MediaViewerPageParams } from '../model/MediaViewerPage/MediaViewerItem'

export interface MediaViewerService {
  download(item: MediaViewerItem): Promise<string>
  share(item: MediaViewerItem): Promise<void>
  save(item: MediaViewerItem): Promise<void>
  openWith(item: MediaViewerItem): Promise<void>
  delete(item: MediaViewerItem): Promise<void>
  canDelete(item: MediaViewerItem): boolean
  paginate(eventId: string, direction: string): Promise<MediaViewerItem[]>
}

@ObservedV2
export class MediaViewerPageViewModel {
  @Trace state: 'loading' | 'success' | 'failure' = 'loading'
  @Trace items: MediaViewerItem[] = []
  @Trace currentIndex: number = 0
  @Trace canShowInfo: boolean = true
  @Trace showRetry: boolean = false
  @Trace showDetails: boolean = false
  @Trace overlayVisible: boolean = true
  @Trace actionError: boolean = false
  private service?: MediaViewerService
  private generation: number = 0
  private paging: boolean = false
  private hasBefore: boolean = true
  private hasAfter: boolean = true

  setService(service: MediaViewerService): void {
    this.service = service
    this.retry()
  }

  load(params?: MediaViewerPageParams): void {
    this.items = params?.items ?? (params?.uri ? [{
      eventId: params.eventId, uri: params.uri, thumbnail: params.thumbnail,
      kind: params.kind, name: params.name, senderName: params.senderName,
      dateSent: params.dateSent, caption: params.caption, validation: params.validation,
      loadState: params.loadState
    } as MediaViewerItem] : [])
    this.currentIndex = Math.max(0, Math.min(params?.currentIndex ?? 0, this.items.length - 1))
    this.canShowInfo = params?.canShowInfo ?? true
    this.state = params?.state ?? (this.items.length > 0 ? 'success' : 'failure')
    if (this.current()?.uri?.startsWith('mxc://') || !this.current()?.uri) this.retry()
  }

  current(): MediaViewerItem | undefined { return this.items[this.currentIndex] }
  navigate(index: number): void {
    if (index < 0 || index >= this.items.length) return
    this.currentIndex = index
    if (this.current()?.uri?.startsWith('mxc://') || !this.current()?.uri) this.retry()
    if (index === 0) this.loadAdjacent('backward')
    if (index === this.items.length - 1) this.loadAdjacent('forward')
  }
  private async loadAdjacent(direction: string): Promise<void> {
    const eventId = this.current()?.eventId
    const service = this.service
    if (!eventId || !service || this.paging || (direction === 'backward' && !this.hasBefore) ||
      (direction === 'forward' && !this.hasAfter)) return
    this.paging = true
    try {
      const page = await service.paginate(eventId, direction)
      const existing: Set<string> = new Set<string>(this.items.map((item: MediaViewerItem) => item.eventId ?? ''))
      const fresh = page.filter((item: MediaViewerItem) => !existing.has(item.eventId ?? ''))
      if (!fresh.length) {
        if (direction === 'backward') this.hasBefore = false
        else this.hasAfter = false
      } else if (direction === 'backward') {
        this.items = fresh.concat(this.items)
        this.currentIndex += fresh.length
      } else {
        this.items = this.items.concat(fresh)
      }
    } catch (_) {
      this.actionError = true
    } finally {
      this.paging = false
    }
  }
  toggleOverlay(): void { this.overlayVisible = !this.overlayVisible }
  async retry(): Promise<void> {
    this.showRetry = false
    this.state = 'loading'
    const item = this.current()
    const service = this.service
    const generation = ++this.generation
    if (!item || !service) { this.state = 'failure'; return }
    try {
      const uri = await service.download(item)
      if (generation !== this.generation) return
      const updated: MediaViewerItem = { eventId: item.eventId, uri: uri, thumbnail: item.thumbnail,
        kind: item.kind, name: item.name, senderName: item.senderName, dateSent: item.dateSent,
        caption: item.caption, validation: 'valid', loadState: 'success' }
      this.items = this.items.map((entry: MediaViewerItem, index: number) => index === this.currentIndex ? updated : entry)
      this.state = 'success'
    } catch (_) {
      if (generation === this.generation) this.state = 'failure'
    }
  }
  cancel(): void {
    this.generation++
    this.state = 'failure'
  }
  private async act(action: string): Promise<void> {
    const service = this.service
    const item = this.current()
    if (!service || !item || this.state !== 'success') { this.actionError = true; return }
    this.actionError = false
    try {
      if (action === 'share') await service.share(item)
      else if (action === 'save') await service.save(item)
      else if (action === 'openWith') await service.openWith(item)
      else if (action === 'delete' && service.canDelete(item)) {
        await service.delete(item)
        this.items = this.items.filter((entry: MediaViewerItem) => entry !== item)
        this.currentIndex = Math.max(0, Math.min(this.currentIndex, this.items.length - 1))
        if (!this.items.length) this.state = 'failure'
      }
    } catch (_) {
      this.actionError = true
    }
  }
  share(): Promise<void> { return this.act('share') }
  save(): Promise<void> { return this.act('save') }
  openWith(): Promise<void> { return this.act('openWith') }
  delete(): Promise<void> { return this.act('delete') }
  canDeleteCurrent(): boolean {
    const item = this.current()
    return !!item && !!this.service?.canDelete(item)
  }
}
