import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { NotificationButtonView } from '../configuration/components/NotificationButtonView/NotificationButtonView'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { mainShell, MainShell } from '../launch/MainShell'
import { ArticleInput, copyArticleInput } from './model/PagePage/Article'
import { TabInput } from './model/TabPage/TabInput'
import { TabPageViewModel } from './viewmodel/TabPageViewModel'
import { AddToReadingListDialog } from '../collection/components/AddToReadingListDialog/AddToReadingListDialog'
import { WikiPageTitle } from '../configuration/components/ArticleCard/ArticleCardModels'

@Builder
export function TabPageBuilder() {
  TabPage()
}

@ComponentV2
export struct TabPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: TabPageViewModel = new TabPageViewModel()
  @Local columns: number = 2
  @Local dragging: number = -1
  @Local offsetX: number = 0
  @Local confirmationVisible: boolean = false
  @Local shell: MainShell = mainShell
  @Local zoom: number = 1
  @Local tip: ResourceStr = ''
  private tipTimer: number = -1
  // OVERLAY: AddToReadingListDialog
  @Local saveVisible: boolean = false

  @Builder
  private saveAllSheet() {
    AddToReadingListDialog({
      titles: this.vm.savedTitles().map((tab: ArticleInput): WikiPageTitle => ({
        wikiSite: tab.wikiSite ?? 'en', text: tab.title ?? tab.pageTitle ?? '',
        displayText: this.vm.label(tab), description: tab.description, thumbUrl: tab.thumbnail
      })), invokeSource: 'allTabs', onDismiss: () => { this.saveVisible = false },
      onAdd: () => {
        this.vm.tabs = this.vm.tabs.map((tab: ArticleInput): ArticleInput => {
          const savedTab = copyArticleInput(tab)
          savedTab.saved = true
          return savedTab
        })
        this.saveVisible = false
        return []
      }
    })
  }

  @Monitor('shell.unreadCount')
  unreadChanged(): void {
    if (this.shell.unreadCount > 0) {
      this.getUIContext().animateTo({ duration: 250, onFinish: () => {
        this.getUIContext().animateTo({ duration: 250 }, () => { this.zoom = 1 })
      } }, () => { this.zoom = 2 })
    }
  }

  aboutToDisappear(): void {
    this.vm.dismiss()
    clearTimeout(this.tipTimer)
  }

  private showTip(text: Resource): void {
    clearTimeout(this.tipTimer)
    this.tip = text
    this.tipTimer = setTimeout(() => { this.tip = '' }, 3000)
  }

  private back(): void {
    if (this.confirmationVisible) {
      this.confirmationVisible = false
    } else if (this.vm.fromPage && this.vm.changed) {
      const empty: ArticleInput = { action: 'closeAll' }
      this.pathStack.pop(this.vm.tabs[0] ?? empty)
    } else {
      this.pathStack.pop()
    }
  }

  private open(tab?: ArticleInput): void {
    if (tab) this.vm.select(tab)
    const target = tab ?? this.vm.newTab()
    if (this.vm.fromPage) {
      this.pathStack.pop(target)
    } else {
      this.pathStack.replacePathByName('PagePage', target)
    }
  }

  @Builder
  options() {
    Menu() {
      MenuItem({ content: $r('app.string.menu_page_new_tab') }).onClick(() => this.open())
      MenuItem({ content: $r('app.string.menu_save_all_tabs') }).onClick(() => {
        if (this.vm.tabs.length && !this.saveVisible) this.saveVisible = true
      })
      MenuItem({ content: $r('app.string.menu_close_all_tabs') }).onClick(() => {
        if (this.vm.tabs.length) this.confirmationVisible = true
      })
      MenuItem({ content: $r('app.string.home') }).onClick(() => {
        mainShell.select('HomeFragment')
        this.pathStack.clear()
      })
    }
  }

  @Builder
  renderToolbar() {
    Row() {
      Image($r('app.media.ic_add_gray_white_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .accessibilityText($r('app.string.menu_new_tab')).accessibilityDescription($r('app.string.menu_new_tab'))
        .onClick(() => this.open())
      Blank()
      Stack() {
        Text(this.vm.tabs.length.toString()).fontSize(10).minFontSize(7).maxFontSize(10)
          .fontWeight(FontWeight.Bold).maxLines(1).fontColor(wikiTheme.primary)
          .textAlign(TextAlign.Center).width(21).height(20)
          .border({ width: 1.5, radius: 4, color: wikiTheme.primary })
      }.width(48).height('100%').accessibilityText($r('app.string.page_tabs_back'))
      .accessibilityDescription($r('app.string.page_tabs_back')).onClick(() => this.back())
      .gesture(LongPressGesture().onAction(() => this.showTip($r('app.string.page_tabs_back'))))
      if (mainShell.accountName) {
        NotificationButtonView({ unreadCount: mainShell.unreadCount, action: () => {
          if (mainShell.accountName) this.pathStack.pushPathByName('NotificationPage', undefined)
        } }).scale({ x: this.zoom, y: this.zoom }).accessibilityText($r('app.string.notifications_activity_title'))
          .accessibilityDescription($r('app.string.notifications_activity_title'))
          .gesture(LongPressGesture().onAction(() => this.showTip($r('app.string.notifications_activity_title'))))
      }
      Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .accessibilityText($r('app.string.menu_feed_overflow_label'))
        .accessibilityDescription($r('app.string.menu_feed_overflow_label'))
        .bindMenu(this.options, { placement: Placement.BottomRight })
    }.width('100%').height(56)
  }

  @Builder
  card(tab: ArticleInput, index: number) {
    Stack({ alignContent: Alignment.TopStart }) {
      WikiCard({ hasBorder: true, containerColor: wikiTheme.paper, action: () => this.open(this.vm.tabs[index]) }) {
        Stack({ alignContent: Alignment.TopEnd }) {
          Column() {
            Row() {
              HtmlText({ text: this.vm.label(tab), style: { size: 14, family: 'serif' },
                lineHeight: 17, color: wikiTheme.primary, maxLines: 2 })
            }.width('100%').padding({ right: 18 })
            HtmlText({ text: tab.description || '', style: { size: 12 },
              lineHeight: 15, color: wikiTheme.placeholder, maxLines: 2 })
            Stack({ alignContent: Alignment.TopStart }) {
              Image($r('app.media.ic_text_placeholder')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.border))
                .width('100%').aspectRatio(2).constraintSize({ maxHeight: '100%' }).objectFit(ImageFit.Contain)
            }.width('100%').layoutWeight(1).margin({ top: 8 })
          }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
          .padding({ top: 8, left: 12, right: 12, bottom: 12 })
          Image($r('app.media.ic_close_black_24dp')).width(48).height(48)
            .padding({ top: 8, right: 8, left: 24, bottom: 24 })
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
            .accessibilityText($r('app.string.button_close_tab')).accessibilityDescription($r('app.string.button_close_tab'))
            .onClick(() => this.vm.close(this.vm.tabs[index]))
        }.width('100%').height('100%')
      }
      Row().width('100%').height('100%').border({ radius: 12, width: index === 0 ? 1.5 : 1,
        color: index === 0 ? wikiTheme.progressive : wikiTheme.border }).hitTestBehavior(HitTestMode.None)
    }.width('100%').height(180).padding(4)
    .translate({ x: this.dragging === index ? this.offsetX : 0 })
    .opacity(this.dragging === index ? Math.max(0, 1 - Math.abs(this.offsetX) / this.cardWidth) : 1)
    .gesture(PanGesture({ direction: PanDirection.Horizontal })
      .onActionStart(() => { this.dragging = index })
      .onActionUpdate((event: GestureEvent) => { this.offsetX = event.offsetX })
      .onActionEnd((event: GestureEvent) => {
        this.dragging = -1
        this.offsetX = 0
        if (Math.abs(event.offsetX) >= this.cardWidth / 2 || Math.abs(event.velocityX) > 600) this.vm.close(this.vm.tabs[index])
      })
      .onActionCancel(() => {
        this.dragging = -1
        this.offsetX = 0
      }))
  }

  @Local cardWidth: number = 180

  @Builder
  confirmation() {
    Stack() {
      Row().width('100%').height('100%').backgroundColor(withAlphaOf(Color.Black, 0.32))
        .onClick(() => { this.confirmationVisible = false })
      Column({ space: 24 }) {
        Text($r('app.string.close_all_tabs_confirm')).fontSize(14).fontColor(wikiTheme.secondary).width('100%')
        Row({ space: 8 }) {
          Button($r('app.string.close_all_tabs_confirm_no')).backgroundColor(Color.Transparent)
            .fontColor(wikiTheme.progressive).onClick(() => { this.confirmationVisible = false })
          Button($r('app.string.close_all_tabs_confirm_yes')).backgroundColor(Color.Transparent)
            .fontColor(wikiTheme.progressive).onClick(() => {
              this.confirmationVisible = false
              this.vm.close()
            })
        }.width('100%').justifyContent(FlexAlign.End)
      }.padding(24).backgroundColor(wikiTheme.paper).borderRadius(28).constraintSize({ maxWidth: 560 })
      .margin({ left: 24, right: 24 })
    }.width('100%').height('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          this.renderToolbar()
          Grid() {
            ForEach(this.vm.tabs, (tab: ArticleInput, index: number) => {
              GridItem() {
                this.card(tab, index)
              }.height(180)
            }, (tab: ArticleInput, index: number) => index.toString() + JSON.stringify(tab))
          }.columnsTemplate('1fr '.repeat(this.columns).trim()).width('100%').layoutWeight(1)
          .padding({ left: 6, right: 6 }).scrollBar(BarState.Auto)
          .onAreaChange((_old: Area, area: Area) => {
            this.columns = Math.max(2, Math.floor(Number(area.width) / 180))
            this.cardWidth = Math.max(1, (Number(area.width) - 12) / this.columns)
          })
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.vm.undoVisible) {
          Row() {
            Text(this.vm.closedTitle ? $r('app.string.tab_item_closed', this.vm.closedTitle) :
              $r('app.string.all_tab_items_closed')).fontColor(wikiTheme.paper).fontSize(14).layoutWeight(1)
            Button($r('app.string.reading_list_item_delete_undo')).backgroundColor(Color.Transparent)
              .fontColor(wikiTheme.paper).onClick(() => this.vm.undo())
          }.padding({ left: 16, right: 8 }).constraintSize({ minHeight: 48 }).backgroundColor(wikiTheme.primary)
          .borderRadius(4).margin(8)
        }
        if (this.tip !== '') {
          Text(this.tip).fontSize(14).fontColor(wikiTheme.paper).padding(12).backgroundColor(wikiTheme.primary)
            .borderRadius(4).margin({ bottom: 48 }).hitTestBehavior(HitTestMode.None)
        }
        if (this.confirmationVisible) {
          this.confirmation()
        }
      }.width('100%').height('100%')
      .bindSheet(this.saveVisible, this.saveAllSheet(), {
        height: 360, detents: [360, SheetSize.LARGE], dragBar: false,
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.saveVisible = false }
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.background)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const input = ctx.pathInfo.param as TabInput
      this.vm.load(input ?? {})
    })
    .onBackPressed(() => {
      this.back()
      return true
    })
  }
}
