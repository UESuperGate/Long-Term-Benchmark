import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { ArticleCard } from '../configuration/components/ArticleCard/ArticleCard'
import { WikiPageTitle } from '../configuration/components/ArticleCard/ArticleCardModels'
import { SearchBarCard } from '../configuration/components/SearchBarCard/SearchBarCard'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { InterestSearchResult, RecommendedReadingListInterestsArgs } from './model/RecommendedReadingListInterestsPage/InterestModels'
import { RecommendedReadingListInterestsPageViewModel } from './viewmodel/RecommendedReadingListInterestsPageViewModel'
import { CollectionStore } from './model/CollectionStore'
import { common } from '@kit.AbilityKit'

@Builder
export function RecommendedReadingListInterestsPageBuilder() {
  RecommendedReadingListInterestsPage()
}

@ComponentV2
export struct RecommendedReadingListInterestsPage {
  @Local private vm: RecommendedReadingListInterestsPageViewModel = new RecommendedReadingListInterestsPageViewModel()
  @Local private collapsed: boolean = false
  @Local private showRandomizeDialog: boolean = false
  @Local private showUndo: boolean = false
  private pathStack: NavPathStack = new NavPathStack()
  private scroller: Scroller = new Scroller()
  private undoTimer: number = -1

  aboutToDisappear(): void {
    if (this.undoTimer >= 0) {
      clearTimeout(this.undoTimer)
    }
    this.undoTimer = -1
  }

  private close(): void {
    if (this.vm.fromSettings) {
      this.vm.commitSelection()
      // Settings opens this page directly or through the source picker; close both picker steps.
      if (this.pathStack.getAllPathName().includes('RecommendedReadingListOnboardingPage')) {
        this.pathStack.popToName('RecommendedReadingListOnboardingPage')
      }
      this.pathStack.pop(true)
    } else {
      this.pathStack.pop()
    }
  }

  private next(): void {
    if (this.vm.count() === 0) {
      return
    }
    this.vm.commitSelection()
    CollectionStore.setBoolean('recommendedReadingListEnabled', true)
    this.pathStack.replacePathByName('ReadingListPage', {
      readingListMode: 'RECOMMENDED', recommendedEnabled: true
    })
  }

  private search(): void {
    this.pathStack.pushPathByName('SearchPage', {
      invokeSource: 'READING_LIST_ACTIVITY', returnLink: true
    } as RoutePayload, (info: PopInfo) => {
      const result = info.result as InterestSearchResult | undefined
      if (result?.extraReturnLinkTitle) {
        this.vm.addSearchTitle(result.extraReturnLinkTitle)
        this.scroller.scrollTo({ xOffset: 0, yOffset: 0, animation: { duration: 300 } })
      }
    })
  }

  private randomize(): void {
    this.vm.randomize()
    this.scroller.scrollTo({ xOffset: 0, yOffset: 0, animation: { duration: 300 } })
    this.showRandomizeDialog = false
    this.showUndo = true
    if (this.undoTimer >= 0) {
      clearTimeout(this.undoTimer)
    }
    this.undoTimer = setTimeout(() => { this.showUndo = false }, 5000)
  }

  private undoRandomize(): void {
    this.vm.restore()
    this.showUndo = false
    if (this.undoTimer >= 0) {
      clearTimeout(this.undoTimer)
    }
    this.undoTimer = -1
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .opacity(this.vm.fromSettings && this.vm.status === 'success' && this.vm.count() === 0 ? 0.5 : 1)
        .accessibilityDescription($r('app.string.search_back_button_content_description'))
        .onClick(() => {
          if (!this.vm.fromSettings || this.vm.status !== 'success' || this.vm.count() > 0) this.close()
        })
      if (this.collapsed) {
        Text($r('app.string.recommended_reading_list_interest_pick_title')).fontSize(20)
          .fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          .opacity(this.collapsed ? 1 : 0).animation({ duration: 300 })
      }
    }.width('100%').height(56).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private articleColumn(left: boolean) {
    Column({ space: 16 }) {
      ForEach(left ? this.vm.leftItems() : this.vm.rightItems(), (item: WikiPageTitle) => {
        ArticleCard({ item: item, isSelected: this.vm.isSelected(item),
          onItemClick: (chosen: WikiPageTitle) => this.vm.toggle(chosen) }).width('100%')
      }, (item: WikiPageTitle) => this.vm.key(item) + '-' + this.vm.isSelected(item).toString() +
        '-' + (item.thumbUrl ?? '') + '-' + (item.description ?? ''))
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private content() {
    Scroll(this.scroller) {
      Column() {
        Text($r('app.string.recommended_reading_list_interest_pick_title'))
          .width('100%').fontSize(22).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
          .padding({ top: 48, bottom: 4, left: 16, right: 16 })
        SearchBarCard({ text: $r('app.string.recommended_reading_list_interest_pick_search_hint'),
          onSearchClick: () => this.search() }).width('100%')
        Row({ space: 16 }) {
          Column() { this.articleColumn(true) }.layoutWeight(1)
          Column() { this.articleColumn(false) }.layoutWeight(1)
        }.width('100%').alignItems(VerticalAlign.Top).margin({ top: 16 })
        Blank().height(64)
      }.width('100%').padding({ left: 16, right: 16 })
        .alignItems(HorizontalAlign.Start)
    }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      .onScroll(() => { this.collapsed = this.scroller.currentOffset().yOffset > 100 })
  }

  @Builder
  private footer() {
    Column() {
      Divider().color(wikiTheme.border)
      Row() {
        if (!this.vm.fromSettings) {
          Image($r('app.media.ic_dice_24')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            .accessibilityDescription($r('app.string.recommended_reading_list_interest_pick_random_button_content_description'))
            .onClick(() => { this.showRandomizeDialog = true })
        } else {
          Blank().width(48)
        }
        Text(this.vm.fromSettings && this.vm.count() === 0 ?
          $r('app.string.recommended_reading_list_interest_select_minimum') :
          $r('app.plural.recommended_reading_list_interest_pick_selected_articles', this.vm.count(), this.vm.count()))
          .fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
          .textAlign(TextAlign.Center).layoutWeight(1).padding({ left: 8, right: 8 })
        if (!this.vm.fromSettings) {
          Image($r('app.media.ic_arrow_forward_black_24dp')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            .opacity(this.vm.count() > 0 ? 1 : 0.5)
            .accessibilityDescription($r('app.string.nav_item_forward')).onClick(() => this.next())
        } else {
          Blank().width(48)
        }
      }.width('100%').height(55).alignItems(VerticalAlign.Center)
    }.width('100%').height(56).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private undoBar() {
    Row() {
      Text($r('app.string.recommended_reading_list_interest_pick_random_snackbar'))
        .fontSize(14).fontColor(wikiTheme.paper).layoutWeight(1)
      Text($r('app.string.recommended_reading_list_interest_pick_random_snackbar_action'))
        .fontSize(14).fontWeight(FontWeight.Bold).fontColor(wikiTheme.paper)
        .onClick(() => this.undoRandomize())
    }.width('100%').padding(16).backgroundColor(wikiTheme.primary)
  }

  @Builder
  private randomizeDialog() {
    Column() { WikipediaAlertDialog({
      title: $r('app.string.recommended_reading_list_interest_pick_random_dialog_title'),
      message: $r('app.string.recommended_reading_list_interest_pick_random_dialog_message'),
      confirmButtonText: $r('app.string.recommended_reading_list_interest_pick_random_dialog_positive_button'),
      dismissButtonText: $r('app.string.recommended_reading_list_interest_pick_random_dialog_negative_button'),
      onConfirmButtonClick: () => this.randomize(),
      onDismissButtonClick: () => { this.showRandomizeDialog = false },
      onDismissRequest: () => { this.showRandomizeDialog = false }
    }) }.width('100%').padding(16).alignItems(HorizontalAlign.Center)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        Column() {
          this.renderToolbar()
          if (this.vm.status === 'loading') {
            Progress({ value: 0, type: ProgressType.Linear }).width('100%')
              .color(wikiTheme.progressive).backgroundColor(wikiTheme.border)
            Blank().layoutWeight(1)
          } else if (this.vm.status === 'error') {
            Column() {
              WikiErrorView({ caught: this.vm.errorMessage, retryForGenericError: true,
                backClickListener: () => this.close(), retryClickListener: () => this.vm.loadItems() })
            }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          } else {
            this.content()
            if (this.showUndo) this.undoBar()
            this.footer()
          }
        }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
        if (this.showRandomizeDialog) {
          Column().width('100%').height('100%').backgroundColor($r('app.color.black_30'))
            .onClick(() => { this.showRandomizeDialog = false })
          this.randomizeDialog()
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        CollectionStore.open(this.getUIContext().getHostContext() as common.UIAbilityContext)
        const args = (ctx.pathInfo.param as RecommendedReadingListInterestsArgs | undefined) ?? {}
        this.vm.initialize(args.fromSettings ?? false)
      })
      .onBackPressed(() => { this.close(); return true })
  }
}
