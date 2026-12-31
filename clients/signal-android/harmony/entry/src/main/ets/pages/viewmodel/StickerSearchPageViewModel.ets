export interface StickerSearchResultMock {
  id: string
  label: Resource
}

@ObservedV2
export class StickerSearchPageViewModel {
  @Trace query: string = ''
  @Trace results: StickerSearchResultMock[] = [
    { id: 'a', label: $r('app.string.MediaKeyboard__search_stickers') },
    { id: 'b', label: $r('app.string.StickerManagement_title_stickers') },
    { id: 'c', label: $r('app.string.StickerManagement_all_tab_label') },
    { id: 'd', label: $r('app.string.StickerManagement_my_stickers_tab_label') }
  ]

  filtered(): StickerSearchResultMock[] {
    if (this.query.length === 0) {
      return this.results
    }
    return this.results.filter((_) => true)
  }
}