import { ColorMetrics } from '@kit.ArkUI'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { ListItemView } from '../configuration/components/ListItemView/ListItemView'
import { NewsArgs, NewsLink } from './model/NewsPage/NewsModels'
import { NewsPageViewModel } from './viewmodel/NewsPageViewModel'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'

const LEAD: number = 240
const TOOLBAR: number = 56
const RANGE: number = LEAD - TOOLBAR

@Builder
export function NewsPageBuilder() {
  NewsPage()
}

@ComponentV2
export struct NewsPage {
  private pathStack: NavPathStack = new NavPathStack()
  private bodyScroller: Scroller = new Scroller()
  @Local vm: NewsPageViewModel = new NewsPageViewModel()
  @Local collapsedBy: number = 0
  private dragStart: number = 0
  // STATE-UNREAD: SaveArticleSheetDialog visibility consumed by overlay integration.
  @Local showSave: boolean = false
  @Local savedTitles: string[] = []

  @Builder
  private saveSheet() {
    if (this.vm.selected) {
      SaveArticleSheetDialog({
        article: { title: this.vm.selected.displayText ?? this.vm.selected.text,
          description: this.vm.selected.description, thumbUrl: this.vm.selected.thumbUrl,
          isSaved: this.savedTitles.includes(this.vm.selected.text) },
        onToggleSaved: () => {
          if (this.vm.selected) {
            const title = this.vm.selected.text
            this.savedTitles = this.savedTitles.includes(title) ?
              this.savedTitles.filter((item: string) => item !== title) : [...this.savedTitles, title]
          }
          this.showSave = false
        },
        onDismiss: () => { this.showSave = false }
      })
    }
  }

  private gradient(): Array<[ResourceColor, number]> {
    const dark = ColorMetrics.resourceColor(wikiTheme.paper).red < 128
    const base = dark ? $r('app.color.black_70') : $r('app.color.black_30')
    const alpha = ColorMetrics.resourceColor(base).alpha
    const stops: Array<[ResourceColor, number]> = []
    for (let i = 0; i < 8; i++) {
      const fraction = i / 7
      stops.push([withAlphaOf(base, Math.floor(alpha * Math.pow(1 - fraction, 3)) / 255), fraction])
    }
    return stops
  }

  @Builder
  leadImage() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image(this.vm.header).width('100%').height(LEAD).objectFit(ImageFit.Cover)
      Column().width('100%').height(LEAD)
        .linearGradient({ direction: GradientDirection.Bottom, colors: this.gradient() })
        .hitTestBehavior(HitTestMode.None)
    }
    .width('100%').height(LEAD).translate({ y: -this.collapsedBy / 2 })
  }

  @Builder
  articles() {
    Scroll(this.bodyScroller) {
      Column() {
        Text(this.vm.story).width('100%').fontFamily('serif').fontSize(16).lineHeight('19.2fp')
          .padding(16).fontColor(wikiTheme.secondary).copyOption(CopyOptions.LocalDevice)
        ForEach(this.vm.links, (link: NewsLink) => {
          Column() {
            ListItemView({
              title: this.vm.title(link).displayText ?? '',
              subtitle: link.description,
              image: link.thumbnailUrl,
              onSelectPage: (background: boolean) => {
                this.vm.open(link, background, this.pathStack, this.getUIContext())
              },
              onSavePage: () => {
                this.vm.save(link)
                // OVERLAY: SaveArticleSheetDialog
                this.showSave = true
              }
            }).opacity(link.availableOffline === false ? 0.5 : 1)
          }.width('100%').padding({ left: this.vm.rtl ? 16 : 14, right: this.vm.rtl ? 14 : 16 })
          Divider().strokeWidth(0.5).color(wikiTheme.border)
        }, (link: NewsLink, index: number) => index.toString() + JSON.stringify(link))
      }.width('100%').alignItems(HorizontalAlign.Start)
    }
    .width('100%').layoutWeight(1).align(Alignment.TopStart)
    .backgroundColor(wikiTheme.paper).scrollBar(BarState.Auto)
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    .onScrollFrameBegin((delta: number) => {
      if (!this.vm.header || (delta < 0 && this.bodyScroller.currentOffset().yOffset > 0)) {
        return { offsetRemain: delta }
      }
      const next = Math.min(RANGE, Math.max(0, this.collapsedBy + delta))
      const used = next - this.collapsedBy
      this.collapsedBy = next
      return { offsetRemain: delta - used }
    })
    .onScrollStop(() => this.snap())
  }

  private snap(): void {
    if (this.collapsedBy > 0 && this.collapsedBy < RANGE) {
      this.getUIContext().animateTo({ curve: Curve.EaseOut }, () => {
        this.collapsedBy = this.collapsedBy < RANGE / 2 ? 0 : RANGE
      })
    }
  }

  @Builder
  renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(TOOLBAR).height(TOOLBAR).padding(16)
        .supportSvg2(true).matchTextDirection(true)
        .colorFilter(tintFilter(this.vm.header && this.collapsedBy < RANGE / 2 ? Color.White : wikiTheme.primary))
        .accessibilityText($r('app.string.search_back_button_content_description'))
        .accessibilityDescription($r('app.string.search_back_button_content_description'))
        .onClick(() => { this.pathStack.pop() })
    }.width('100%').height(TOOLBAR)
    .backgroundColor(!this.vm.header || this.collapsedBy > LEAD - 2 * TOOLBAR ? wikiTheme.paper : Color.Transparent)
    .hitTestBehavior(HitTestMode.Transparent)
  }

  build() {
    NavDestination() {
      Column() {
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.vm.header) {
            this.leadImage()
          }
          this.renderToolbar()
        }
        .width('100%').height(this.vm.header ? LEAD - this.collapsedBy : TOOLBAR).clip(true)
        .gesture(PanGesture({ direction: PanDirection.Vertical })
          .onActionStart(() => { this.dragStart = this.collapsedBy })
          .onActionUpdate((event: GestureEvent) => {
            if (this.vm.header && this.bodyScroller.currentOffset().yOffset <= 0) {
              this.collapsedBy = Math.min(RANGE, Math.max(0, this.dragStart - event.offsetY))
            }
          })
          .onActionEnd(() => this.snap())
          .onActionCancel(() => this.snap()))
        this.articles()
      }
      .width('100%').height('100%').direction(this.vm.rtl ? Direction.Rtl : Direction.Ltr)
      .bindSheet(this.showSave, this.saveSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.showSave = false }
      })
    }
    .hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.load(ctx.pathInfo.param as NewsArgs)
    })
  }
}
