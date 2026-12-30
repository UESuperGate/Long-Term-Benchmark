import { LengthMetrics } from '@kit.ArkUI'
import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { DayArticle, DayParams, DayEvent } from './model/OnThisDayPage/DayEvent'
import { OnThisDayPageViewModel } from './viewmodel/OnThisDayPageViewModel'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'

@Builder
export function OnThisDayPageBuilder() {
  OnThisDayPage()
}

@ComponentV2
struct EventMarker {
  @Local sizeScale: number = 1

  build() {
    Stack() {
      Image($r('app.media.otd_radio')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
        .width(8).height(8).scale({ x: this.sizeScale, y: this.sizeScale })
    }.width(26).height(26).backgroundColor(wikiTheme.paper)
    .onVisibleAreaChange([0], (visible: boolean) => {
      if (visible) {
        this.sizeScale = 1
        this.getUIContext().animateTo({ duration: 1000, iterations: 2, playMode: PlayMode.Alternate,
          curve: Curve.EaseInOut, onFinish: () => { this.sizeScale = 1 } }, () => { this.sizeScale = 2.5 })
      }
    })
  }
}

@ComponentV2
export struct OnThisDayPage {
  private pathStack: NavPathStack = new NavPathStack()
  private list: Scroller = new Scroller()
  @Local vm: OnThisDayPageViewModel = new OnThisDayPageViewModel()
  @Local picker: boolean = false
  @Local headerHeight: number = 0
  @Local scrolled: number = 0
  // STATE-UNREAD: SaveArticleSheetDialog is mounted by the integration step at the OVERLAY marker.
  @Local showSave: boolean = false

  @Builder
  private saveSheet() {
    if (this.vm.selected) {
      SaveArticleSheetDialog({
        article: { title: this.vm.selected.title, description: this.vm.selected.description,
          thumbUrl: this.vm.selected.thumbnailUrl, isSaved: this.vm.selected.saved ?? false },
        onToggleSaved: () => {
          if (this.vm.selected) this.vm.selected.saved = !this.vm.selected.saved
          this.showSave = false
        },
        onDismiss: () => { this.showSave = false }
      })
    }
  }

  aboutToDisappear(): void {
    this.vm.cancel()
  }

  private goTo(index: number): void {
    this.list.scrollToIndex(index > 0 ? index + 1 : 0, false, ScrollAlign.START)
  }

  private reload(date: Date): void {
    this.picker = false
    this.goTo(0)
    this.scrolled = 0
    this.vm.load(date, (index: number) => this.goTo(index))
  }

  private open(page: DayArticle): void {
    const history: RoutePayload = { title: page.title, source: 24 }
    const args: RoutePayload = {
      title: page.title, wikiSite: this.vm.wikiSite, inNewTab: true,
      action: 'org.wikipedia.load_in_new_tab', historyEntry: history
    }
    this.pathStack.pushPathByName('PagePage', args)
  }

  @Builder
  dayButton() {
    Row({ space: 8 }) {
      Text(this.vm.label(this.vm.date)).fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.progressive)
      Image($r('app.media.ic_arrow_drop_down_black_24dp')).supportSvg2(true)
        .colorFilter(tintFilter(wikiTheme.progressive)).width(24).height(24)
    }.accessibilityText($r('app.string.on_this_day_open_date_picker'))
    .accessibilityDescription($r('app.string.on_this_day_open_date_picker'))
    .onClick(() => {
      this.vm.openCalendar()
      this.picker = true
    })
  }

  @Builder
  renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .width(56).height(56).padding(16).matchTextDirection(true).onClick(() => { this.pathStack.pop() })
      if (this.headerHeight > 0 && this.scrolled >= this.headerHeight) {
        this.dayButton()
      }
      Blank()
      if (!this.vm.matches(new Date(), this.vm.date.getMonth(), this.vm.date.getDate())) {
        Stack({ alignContent: Alignment.TopStart }) {
          Image($r('app.media.ic_empty_event')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
            .width(24).height(24)
          Text(new Date().getDate().toLocaleString()).fontColor(wikiTheme.progressive).textAlign(TextAlign.Center)
            .minFontSize(4).maxFontSize(10).width(12).height(10).margin({ left: 6, top: 8 })
        }.margin({ right: 16 }).onClick(() => this.reload(new Date()))
      }
    }.width('100%').height(56).backgroundColor(wikiTheme.paper)
  }

  @Builder
  header() {
    Column() {
      Text($r('app.string.on_this_day_card_title')).fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
      this.dayButton()
      Text(this.vm.events.length > 0 ? $r('app.string.events_count_text', this.vm.events.length.toString(),
        this.vm.yearLabel(this.vm.events[this.vm.events.length - 1].year), this.vm.events[0].year) : '')
        .fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
    }.width('100%').padding({ left: 16 }).alignItems(HorizontalAlign.Start)
    .onAreaChange((_, area) => { this.headerHeight = Number(area.height) })
    .opacity(1 - Math.min(1, this.scrolled / Math.max(1, this.headerHeight)))

  }

  @Builder
  monthArrow(direction: number) {
    Image($r('app.media.ic_chevron_forward_white_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
      .width(24).height(24).scale({ x: direction })
      .accessibilityDescription(direction < 0 ? $r('app.string.on_this_day_dialog_previous_month') : $r('app.string.on_this_day_dialog_next_month'))
      .accessibilityText(direction < 0 ? $r('app.string.on_this_day_dialog_previous_month') :
        $r('app.string.on_this_day_dialog_next_month'))
      .onClick(() => { this.vm.month = (this.vm.month + direction + 12) % 12 })
  }

  @Builder
  calendar() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor($r('app.color.black')).opacity(0.32)
        .onClick(() => { this.picker = false })
      Scroll() {
        Column() {
          Column() {
            Text($r('app.string.on_this_day_card_title')).fontSize(16).fontWeight(FontWeight.Medium)
              .fontColor(wikiTheme.primary).opacity(0.7)
            Text(this.vm.label(this.vm.pending, true)).fontSize(34).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
          }.height(110).width('100%').alignItems(HorizontalAlign.Start).padding({ top: 24, left: 24, right: 24 })
          Row() {
            this.monthArrow(-1)
            Text(this.vm.monthName()).fontWeight(FontWeight.Medium).fontSize(14).fontColor(wikiTheme.primary)
              .layoutWeight(1).textAlign(TextAlign.Center)
            this.monthArrow(1)
          }.width('100%').padding({ left: 16, right: 16, top: 16 })
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.vm.days(), (day: number) => {
              Stack() {
                Text(day.toLocaleString()).fontSize(12).width(40).height(40).textAlign(TextAlign.Center)
                  .fontWeight(this.vm.matches(this.vm.pending, this.vm.month, day) ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.vm.matches(this.vm.pending, this.vm.month, day) ? wikiTheme.paper :
                    this.vm.matches(new Date(), this.vm.month, day) ? wikiTheme.progressive : wikiTheme.primary)
                  .borderRadius(20).backgroundColor(this.vm.matches(this.vm.pending, this.vm.month, day) ?
                    wikiTheme.progressive : Color.Transparent)
              }.width('14.2857%').onClick(() => { this.vm.pending = new Date(2016, this.vm.month, day) })
            }, (day: number) => this.vm.month + '-' + day)
          }.width('100%').padding({ left: 16, right: 16, top: 24 })
          Blank()
          Row({ space: 24 }) {
            Text($r('app.string.custom_date_picker_dialog_cancel_button_text')).fontSize(14)
              .fontColor(wikiTheme.progressive).onClick(() => { this.picker = false })
            Text($r('app.string.custom_date_picker_dialog_ok_button_text')).fontSize(14)
              .fontColor(wikiTheme.progressive).onClick(() => this.reload(this.vm.pending))
          }.width('100%').height(48).justifyContent(FlexAlign.End).padding({ right: 24 })
        }.width('100%').height(432 + 48).backgroundColor(wikiTheme.paper)
      }.align(Alignment.TopStart).height(480).width(320).constraintSize({ maxWidth: '100%', maxHeight: '100%' }).borderRadius(16).clip(true)
    }.width('100%').height('100%')
  }

  @Builder
  menu(page: DayArticle) {
    Menu() {
      MenuItem({ content: $r('app.string.menu_long_press_open_page') }).onClick(() => this.open(page))
      MenuItem({ content: $r('app.string.menu_long_press_open_in_new_tab') }).onClick(() => {
        this.vm.background(page)
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.article_opened_in_background_tab') })
      })
      MenuItem({ content: page.saved ? $r('app.string.link_preview_dialog_saved_button') :
        $r('app.string.feed_card_add_to_default_list') }).onClick(() => {
        this.vm.selected = page
        // OVERLAY: SaveArticleSheetDialog
        this.showSave = true
      })
      MenuItem({ content: $r('app.string.menu_page_share') }).onClick(() => {
        this.vm.share(page, this.getUIContext().getHostContext() as common.UIAbilityContext)
      })
      MenuItem({ content: $r('app.string.menu_long_press_copy_page') }).onClick(() => {
        this.vm.copy(page).then(() => {
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.address_copied') })
        }).catch(() => {})
      })
    }
  }

  @Builder
  article(page: DayArticle) {
    Column() {
      WikiCard({ hasBorder: true, action: () => this.open(page) }) {
        Column() {
          if (page.thumbnailUrl) {
            Image(page.thumbnailUrl).width('100%').height(148).objectFit(ImageFit.Cover)
          }
          Column() {
            HtmlText({ text: page.title, style: { size: 16, weight: FontWeight.Bold },
              maxLines: page.description ? 1 : 2, lineHeight: 21 })
            if (page.description) {
              Text(page.description).fontSize(16).lineSpacing(LengthMetrics.fp(5)).fontColor(wikiTheme.primary).margin({ top: 3 })
                .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 16 }).alignItems(HorizontalAlign.Start)
        }.width('100%')
      }
    }.width('100%').padding({ left: 8, right: 8, bottom: 16 })
    .bindContextMenu(this.menu.bind(this, page), ResponseType.LongPress)
  }

  @Builder
  event(item: DayEvent) {
    Column() {
      Row({ space: 6 }) {
        EventMarker()
        Text(this.vm.yearLabel(item.year)).fontWeight(FontWeight.Bold).fontSize(20).fontColor(wikiTheme.progressive)
      }.margin({ left: -13.5 })
      Text(this.vm.elapsed(item.year)).fontSize(16).fontColor(wikiTheme.primary).fontWeight(FontWeight.Bold)
        .margin({ left: 19, right: 12, top: 2, bottom: 2 })
      if (item.text) {
        Text(item.text).fontSize(16).fontColor(wikiTheme.primary).lineSpacing(LengthMetrics.fp(8)).copyOption(CopyOptions.LocalDevice)
          .margin({ left: 19, right: 12, top: 2, bottom: 2 })
      }
      if (item.pages.length > 0) {
        Column() {
          Swiper() {
            ForEach(item.pages, (page: DayArticle) => {
              this.article(page)
            }, (page: DayArticle) => JSON.stringify(page))
          }.width('100%').loop(false).cachedCount(2)
          .indicator(item.pages.length > 1 ? Indicator.dot().itemWidth(8).itemHeight(8)
            .selectedItemWidth(8).selectedItemHeight(8).color(wikiTheme.border)
            .selectedColor(wikiTheme.progressive).bottom(0) : false)
        }.width('100%').padding({ top: 8, left: 12, bottom: item.pages.length > 1 ? 32 : 0 })
      }
    }.alignItems(HorizontalAlign.Start).width('100%').padding({ top: 8, bottom: 24, right: 3 })
    .borderWidth({ left: 1 }).borderColor(wikiTheme.border)
  }

  @Builder
  footer() {
    Column() {
      Text($r('app.string.on_this_day_end_of_scroll_message')).height(48).fontSize(20)
        .fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
      Button() {
        Row({ space: 8 }) {
          Text($r('app.string.on_this_day_back_to_future')).fontSize(14).fontColor(wikiTheme.paper)
          Image($r('app.media.ic_baseline_arrow_up_alt_24')).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.paper)).width(24).height(24)
        }.padding({ left: 16, right: 16 })
      }.backgroundColor(wikiTheme.progressive).onClick(() => this.goTo(0))
    }.width('100%').padding({ left: 16, bottom: 16 }).alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          this.renderToolbar()
          List({ scroller: this.list }) {
            ListItem() {
              this.header()
            }
            if (this.vm.loading) {
              ListItem() {
                Row() {
                  LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
                }.width('100%').justifyContent(FlexAlign.Center).padding({ top: 48 })
              }
            } else if (this.vm.errorType) {
              ListItem() {
                WikiErrorView({ errorType: this.vm.errorType, backClickListener: () => { this.pathStack.pop() },
                  retryClickListener: () => this.reload(this.vm.date) })
              }
            } else {
              ForEach(this.vm.events, (item: DayEvent, index: number) => {
                ListItem() {
                  Column() {
                    this.event(item)
                  }.width('100%').padding({ left: 27, top: index === 0 ? 24 : 0 })
                }
              }, (item: DayEvent, index: number) => index + JSON.stringify(item))
              ListItem() {
                this.footer()
              }
            }
          }.width('100%').layoutWeight(1)
          .onDidScroll(() => { this.scrolled = Math.max(0, this.list.currentOffset().yOffset) })
        }.width('100%').height('100%')
        if (this.picker) {
          this.calendar()
        }
      }.width('100%').height('100%')
      .bindSheet(this.showSave, this.saveSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.showSave = false }
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.start((ctx.pathInfo.param as DayParams) ?? {}, (index: number) => this.goTo(index))
    })
    .onBackPressed(() => {
      if (this.picker) {
        this.picker = false
        return true
      }
      return false
    })
  }
}
