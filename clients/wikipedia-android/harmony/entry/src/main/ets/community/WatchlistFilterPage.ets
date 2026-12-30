import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { FilterHeader } from '../configuration/components/FilterHeader/FilterHeader'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { LanguageRequest } from '../configuration/model/WikipediaLanguagesPage/LanguageResults'
import { FilterGroup, FilterOption, groups } from './model/WatchlistFilterPage/FilterGroup'
import { WatchlistFilterPageViewModel } from './viewmodel/WatchlistFilterPageViewModel'

@Builder
export function WatchlistFilterPageBuilder() {
  WatchlistFilterPage()
}

@ComponentV2
export struct WatchlistFilterPage {
  @Local private vm: WatchlistFilterPageViewModel = new WatchlistFilterPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()
  private scroller: Scroller = new Scroller()

  private editLanguages(): void {
    const request: LanguageRequest = { invokeSource: 'WATCHLIST_FILTER_ACTIVITY' }
    this.pathStack.pushPathByName('WikipediaLanguagesPage', request, async () => {
      await this.vm.refresh()
      this.scroller.scrollEdge(Edge.Top)
    })
  }

  @Builder
  resetAction() {
    if (this.vm.changed()) {
      Text($r('app.string.watchlist_filter_reset_button')).fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor(wikiTheme.progressive).height(48).padding({ left: 12, right: 12 })
        .onClick(async () => {
          await this.vm.reset()
          this.scroller.scrollEdge(Edge.Top)
        })
    }
  }

  @Builder
  mark(multiple: boolean) {
    Image(multiple ? $r('app.media.ic_check_borderless') : $r('app.media.ic_baseline_radio_button_checked_24'))
      .width(20).height(20).margin({ right: 14 }).objectFit(ImageFit.None).clip(true)
      .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
  }

  @Builder
  language(code: string) {
    Row() {
      if (code.length > 0) {
        Stack() {
          Text(code.toUpperCase().split('-').join('-\n')).width(21).height(20)
            .textAlign(TextAlign.Center).fontColor(wikiTheme.placeholder).fontWeight(FontWeight.Bold)
            .minFontSize(1).maxFontSize(10).padding({ left: 2, right: 2 })
            .border({ radius: 4, width: 1.5, color: wikiTheme.placeholder })
        }.width(24).height(24).margin({ right: 14 })
      }
      Text(code.length > 0 ? this.vm.languageTitle(code) : $r('app.string.watchlist_filter_all_text'))
        .fontSize(16).lineHeight(24).fontColor(wikiTheme.primary).layoutWeight(1).padding({ right: 8 })
      if (code.length > 0 ? !this.vm.excluded.includes(code) : this.vm.allSelected()) {
        this.mark(true)
      }
    }.height(48).width('100%').padding({ left: 24 }).backgroundColor(wikiTheme.paper)
    .onClick(async () => { await this.vm.toggleLanguage(code) })
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({
          title: $r('app.string.watchlist_filter_title'),
          onNavigationClick: () => { this.pathStack.pop() },
          actions: () => { this.resetAction() }
        })
        Scroll(this.scroller) {
          Column() {
            FilterHeader({ title: $r('app.string.watchlist_filter_wiki_filter_header'), watchlist: true })
            this.language('')
            ForEach(this.vm.languages, (code: string) => {
              this.language(code)
            }, (code: string) => code + ':' + this.vm.excluded.includes(code))
            Row() {
              Image($r('app.media.ic_mode_edit_white_24dp')).width(24).height(24).margin({ right: 14 })
                .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
              Text($r('app.string.notifications_filter_update_app_languages')).layoutWeight(1)
                .fontSize(16).lineHeight(24).fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive)
            }.width('100%').height(48).padding({ left: 24, right: 8 }).onClick(() => this.editLanguages())
            // FOREACH-KEY: Group titles and option labels are fixed for this filter sheet; included state changes in nested keys.
            ForEach(groups, (group: FilterGroup) => {
              FilterHeader({ title: group.title, watchlist: true })
              ForEach(group.options, (option: FilterOption) => {
                Row() {
                  Text(option.title).layoutWeight(1).padding({ right: 8 })
                    .fontSize(16).lineHeight(24).fontColor(wikiTheme.primary)
                  if (this.vm.included.includes(option.code)) {
                    this.mark(group.multiple)
                  }
                }.width('100%').height(48).padding({ left: 24 }).backgroundColor(wikiTheme.paper)
                .onClick(async () => { await this.vm.choose(group, option.code) })
              }, (option: FilterOption) => option.code + ':' + this.vm.included.includes(option.code))
            }, (group: FilterGroup) => group.options[0].code + ':' +
              group.options.map((option: FilterOption) => this.vm.included.includes(option.code)).join(','))
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).width('100%').align(Alignment.TopStart).scrollBar(BarState.Auto)
      }.width('100%').height('100%').padding({ bottom: 24 })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady(async (ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      await this.vm.refresh(this.getUIContext().getHostContext()!)
    })
  }
}
