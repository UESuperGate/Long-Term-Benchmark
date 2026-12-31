import { MediaOverviewPageViewModel } from './viewmodel/MediaOverviewPageViewModel'

@Builder
export function MediaOverviewPageBuilder() {
  MediaOverviewPage()
}

@ComponentV2
export struct MediaOverviewPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: MediaOverviewPageViewModel = new MediaOverviewPageViewModel()
  @Local private showSort: boolean = false

  @Builder
  tab(label: Resource, index: number) {
    Text(label)
      .fontWeight(this.model.tab === index ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.model.tab === index ? $r('app.color.signal_text_primary') : $r('app.color.signal_text_secondary'))
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .onClick(() => { this.model.tab = index })
  }

  @Builder
  sortOption(label: Resource, index: number) {
    Text(label).padding(16).width('100%').onClick(() => {
      this.model.sorting = index
      this.showSort = false
    })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_left_24')).width(24).height(24)
            .onClick(() => this.pathStack.pop())
          // TODO(data-layer): per-thread title comes from its recipient.
          Text($r('app.string.MediaOverviewActivity_All_storage_use')).fontSize(22).layoutWeight(1)
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        Scroll() {
          Row() {
            this.tab($r('app.string.MediaOverviewActivity_Media'), 0)
            this.tab($r('app.string.MediaOverviewActivity_Files'), 1)
            this.tab($r('app.string.MediaOverviewActivity_Audio'), 2)
            this.tab($r('app.string.MediaOverviewActivity_Links'), 3)
            this.tab($r('app.string.MediaOverviewActivity_All'), 4)
          }
        }.scrollable(ScrollDirection.Horizontal).align(Alignment.Start).width('100%')
        Row() {
          Text(this.model.sorting === 0 ? $r('app.string.MediaOverviewActivity_Newest') :
            this.model.sorting === 1 ? $r('app.string.MediaOverviewActivity_Oldest') :
              $r('app.string.MediaOverviewActivity_Storage_used'))
            .fontWeight(FontWeight.Bold).onClick(() => { this.showSort = !this.showSort })
          Blank()
          if (this.model.tab === 0) {
            Image(this.model.detail ? $r('app.media.symbol_grid_square_24') : $r('app.media.symbol_list_bullet_24'))
              .width(24).height(24).onClick(() => { this.model.detail = !this.model.detail })
          }
        }.width('100%').padding({ left: 16, right: 16, top: 24, bottom: 12 })
        if (this.showSort) {
          Column() {
            this.sortOption($r('app.string.MediaOverviewActivity_Newest'), 0)
            this.sortOption($r('app.string.MediaOverviewActivity_Oldest'), 1)
            this.sortOption($r('app.string.MediaOverviewActivity_Storage_used'), 2)
          }.width('100%')
        }
        if (!this.model.hasMedia) {
          Text($r('app.string.media_overview_activity__no_media')).fontSize(24)
            .width('100%').layoutWeight(1).textAlign(TextAlign.Center)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('app.color.signal_colorBackground'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
