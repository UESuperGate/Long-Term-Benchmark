import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct PageItemView {
  @Param title: string = ''
  @Param titleTypeface: FontWeight = FontWeight.Normal
  @Param titleMaxLines: number = 2
  @Param description: string | undefined = undefined
  @Param descriptionMaxLines: number = 2
  @Param imageUrl: string | undefined = undefined
  @Param imageVisible: boolean = true
  @Param selected: boolean = false
  @Param secondaryActionIcon: Resource | undefined = undefined
  @Param progress: number = 0
  @Param circularProgressVisible: boolean = false
  @Param actionHint: ResourceStr = ''
  @Param readingLists: string[] = []
  @Param searchQuery: string = ''
  @Param greyedOut: boolean = false
  @Param read: boolean = false
  @Event action?: () => void
  @Event onLongClick?: () => void
  @Event onActionClick?: () => void
  @Event onListChipClick?: (item: string) => void

  private keywordStart(): number {
    return this.searchQuery ? this.title.toLowerCase().indexOf(this.searchQuery.toLowerCase()) : -1
  }

  build() {
    Row({ space: 8 }) {
      if (this.selected) {
        Image($r('app.media.check_circle_24px')).width(40).height(40).padding(8).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
      } else if (this.imageVisible && this.imageUrl) {
        Image(this.imageUrl).opacity(this.greyedOut ? 0.5 : 1).width(40).height(40).objectFit(ImageFit.Cover)
      }
      Column({ space: 4 }) {
        Text() {
          if (this.keywordStart() >= 0) {
            Span(this.title.substring(0, this.keywordStart()))
            Span(this.title.substring(this.keywordStart(), this.keywordStart() + this.searchQuery.length)).fontWeight(FontWeight.Bold)
            Span(this.title.substring(this.keywordStart() + this.searchQuery.length))
          } else {
            Span(this.title)
          }
        }.opacity(this.greyedOut ? 0.5 : 1).fontSize(16).fontWeight(this.titleTypeface).maxLines(this.titleMaxLines)
          .fontColor(this.read ? wikiTheme.secondary : wikiTheme.primary).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.description) {
          Text(this.description).opacity(this.greyedOut ? 0.5 : 1).fontSize(14).fontColor(wikiTheme.secondary)
            .maxLines(this.descriptionMaxLines).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        if (this.readingLists.length > 0) {
          Scroll() {
            Row({ space: 8 }) {
              ForEach(this.readingLists, (item: string) => {
                Text(item).fontSize(12).fontColor(wikiTheme.primary).padding(6)
                  .border({ width: 1, color: wikiTheme.border, radius: 12 }).onClick(() => this.onListChipClick?.(item))
              }, (item: string) => item)
            }
          }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      if (this.circularProgressVisible) {
        Progress({ value: this.progress, total: 100, type: ProgressType.Ring }).height(24).width(24)
      } else if (this.secondaryActionIcon) {
        Image(this.secondaryActionIcon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
          .accessibilityText(this.actionHint as string).accessibilityDescription(this.actionHint as string).onClick(this.onActionClick)
      }
    }.padding({ top: 16, bottom: 16 }).width('100%')
    .backgroundColor(this.selected || this.read ? wikiTheme.background : Color.Transparent).onClick(this.action)
    .gesture(LongPressGesture().onAction(() => this.onLongClick?.()))
  }
}
