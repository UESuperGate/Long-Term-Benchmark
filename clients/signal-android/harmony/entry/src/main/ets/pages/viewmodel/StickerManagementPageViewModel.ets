export interface StickerPackMock {
  id: string
  title: Resource
  installed: boolean
}

@ObservedV2
export class StickerManagementPageViewModel {
  @Trace tab: number = 0
  @Trace selectionMode: boolean = false
  @Trace packs: StickerPackMock[] = [
    { id: '1', title: $r('app.string.StickerManagement_signal_artist_series_header'), installed: true },
    { id: '2', title: $r('app.string.StickerManagement_shared_with_you_header'), installed: false }
  ]
}