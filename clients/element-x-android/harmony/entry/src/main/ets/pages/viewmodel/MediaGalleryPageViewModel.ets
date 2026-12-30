import { GalleryMediaItem, MediaGalleryPageParams } from '../model/MediaGalleryPage/GalleryMediaItem'

export interface MediaGalleryPageResult {
  items: GalleryMediaItem[]
  hasMore: boolean
}

export interface MediaGalleryService {
  load(roomId: string, mode: string): Promise<MediaGalleryPageResult>
  loadMore(roomId: string, mode: string): Promise<MediaGalleryPageResult>
  share(item: GalleryMediaItem): Promise<void>
  save(item: GalleryMediaItem): Promise<void>
  openWith(item: GalleryMediaItem): Promise<void>
  delete(item: GalleryMediaItem): Promise<void>
  canDelete(item: GalleryMediaItem): boolean
}

@ObservedV2
export class MediaGalleryPageViewModel {
  @Trace roomName: string = ''
  @Trace mode: string = 'images'
  @Trace state: string = 'loading'
  @Trace imageAndVideoItems: GalleryMediaItem[] = []
  @Trace fileItems: GalleryMediaItem[] = []
  @Trace selectedItemId: string = ''
  @Trace showDetails: boolean = false
  @Trace showDeleteConfirmation: boolean = false
  @Trace hasMore: boolean = false
  @Trace busy: boolean = false
  @Trace error: string = ''
  private roomId: string = ''
  private service?: MediaGalleryService
  private generation: number = 0

  setService(service: MediaGalleryService): void {
    this.service = service
    if (this.roomId) this.refresh()
  }

  load(params?: MediaGalleryPageParams): void {
    this.roomName = params?.roomName ?? ''
    this.roomId = params?.roomId ?? ''
    this.state = params?.state ?? (params?.imageAndVideoItems || params?.fileItems ? 'success' : 'loading')
    this.imageAndVideoItems = params?.imageAndVideoItems ?? []
    this.fileItems = params?.fileItems ?? []
    if (this.service && this.roomId) this.refresh()
    else if (!params?.imageAndVideoItems && !params?.fileItems) this.state = 'failure'
  }
  changeMode(mode: string): void {
    if (mode === this.mode) return
    this.mode = mode
    if (this.service && this.roomId) this.refresh()
  }
  items(): GalleryMediaItem[] { return this.mode === 'images' ? this.imageAndVideoItems : this.fileItems }
  private setItems(items: GalleryMediaItem[]): void {
    if (this.mode === 'images') this.imageAndVideoItems = items
    else this.fileItems = items
  }
  async refresh(): Promise<void> {
    const service = this.service
    const roomId = this.roomId
    if (!service || !roomId) return
    const generation = ++this.generation
    const mode = this.mode
    this.state = 'loading'
    this.error = ''
    try {
      const page = await service.load(roomId, mode)
      if (generation !== this.generation) return
      this.setItems(page.items)
      this.hasMore = page.hasMore
      this.state = 'success'
    } catch (_) {
      if (generation === this.generation) this.state = 'failure'
    }
  }
  async loadMore(): Promise<void> {
    const service = this.service
    const roomId = this.roomId
    if (!service || !roomId || !this.hasMore || this.busy) return
    this.busy = true
    const generation = this.generation
    const mode = this.mode
    try {
      const page = await service.loadMore(roomId, mode)
      if (generation !== this.generation) return
      this.setItems(this.items().concat(page.items))
      this.hasMore = page.hasMore
    } catch (_) {
      if (generation === this.generation) this.error = 'loadMore'
    } finally {
      this.busy = false
    }
  }
  selected(): GalleryMediaItem | undefined { return this.items().find((item: GalleryMediaItem) => item.id === this.selectedItemId) }
  canDeleteSelected(): boolean {
    const item = this.selected()
    return !!item && !!this.service?.canDelete(item)
  }
  async act(action: string): Promise<void> {
    const service = this.service
    const item = this.selected()
    if (!service || !item || this.busy) { this.error = action; return }
    this.busy = true
    this.error = ''
    try {
      if (action === 'share') await service.share(item)
      else if (action === 'save') await service.save(item)
      else if (action === 'openWith') await service.openWith(item)
      else if (action === 'delete' && service.canDelete(item)) {
        await service.delete(item)
        this.setItems(this.items().filter((entry: GalleryMediaItem) => entry.id !== item.id))
      }
      this.showDetails = false
      this.showDeleteConfirmation = false
    } catch (_) {
      this.error = action
    } finally {
      this.busy = false
    }
  }
  showInfo(itemId: string): void {
    this.selectedItemId = itemId
    this.showDetails = true
  }
}
