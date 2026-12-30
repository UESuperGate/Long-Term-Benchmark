import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct SyntaxHighlightViewAdapter {
  @Param pageTitle: string = ''
  @Param editText: string = ''
  @Param invokeSource: string = ''
  @Param isFromDiff: boolean = false
  @Param showUserMention: boolean = false
  @Event requestInsertMedia?: () => void
  @Event onRequestInsertLink?: () => void
  @Event onRequestInsertTemplate?: () => void
  @Event onPreviewLink?: (title: string) => void
  @Event onSyntaxOverlayCollapse?: () => void
  @BuilderParam formatting?: () => void
  @BuilderParam headings?: () => void
  @BuilderParam keyboard?: () => void
  @Local panel: number = 0

  private collapse(): void {
    this.panel = 0
    this.onSyntaxOverlayCollapse?.()
  }

  build() {
    Column() {
      Scroll() {
        Row() {
        if (this.keyboard) {
          this.keyboard()
        }
        Image($r('app.media.ic_icon_format_size')).width(44).height(44).padding(10)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => { this.panel = this.panel === 1 ? 0 : 1 })
        Image($r('app.media.ic_format_heading2_24')).width(44).height(44).padding(10)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => { this.panel = this.panel === 2 ? 0 : 2 })
        Image($r('app.media.ic_link_black_24dp')).width(44).height(44).padding(10)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(this.onRequestInsertLink)
        Image($r('app.media.ic_image_black_24dp')).width(44).height(44).padding(10)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(this.requestInsertMedia)
        Image($r('app.media.ic_manage_template')).width(44).height(44).padding(10)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(this.onRequestInsertTemplate)
        if (this.panel !== 0) {
          Image($r('app.media.ic_close_black_24dp')).width(44).height(44).padding(10)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => this.collapse())
        }
        }.justifyContent(FlexAlign.Start)
      }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
      if (this.panel === 1 && this.formatting) {
        this.formatting()
      } else if (this.panel === 2 && this.headings) {
        this.headings()
      }
    }.backgroundColor(wikiTheme.paper)
  }
}
