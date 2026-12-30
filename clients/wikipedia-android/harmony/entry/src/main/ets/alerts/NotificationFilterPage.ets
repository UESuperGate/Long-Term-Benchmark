import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { FilterHeader } from '../configuration/components/FilterHeader/FilterHeader'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { LanguageRequest } from '../configuration/model/WikipediaLanguagesPage/LanguageResults'
import { NoticeFilters } from './model/NotificationPage/Notice'
import { FilterOption } from './model/NotificationFilterPage/FilterOption'
import { NotificationFilterPageViewModel } from './viewmodel/NotificationFilterPageViewModel'
import { wikipediaLanguages } from '../configuration/viewmodel/WikipediaLanguagesPageViewModel'
import { common } from '@kit.AbilityKit'

@Builder
export function NotificationFilterPageBuilder() {
  NotificationFilterPage()
}

@ComponentV2
export struct NotificationFilterPage {
  @Local private vm: NotificationFilterPageViewModel = new NotificationFilterPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()
  private filters: NoticeFilters = new NoticeFilters()
  private languagesChanged: boolean = false

  aboutToDisappear(): void {
    this.vm.save(this.filters)
  }

  private close(): void {
    this.vm.save(this.filters)
    this.pathStack.pop(this.languagesChanged ? 2 : -1)
  }

  private editLanguages(): void {
    const request: LanguageRequest = { invokeSource: 'NOTIFICATION' }
    this.pathStack.pushPathByName('WikipediaLanguagesPage', request, () => {
      this.languagesChanged = true
      void this.vm.load(this.filters, this.getUIContext().getHostContext() as common.UIAbilityContext)
    })
  }

  @Builder
  checkmark() {
    Image($r('app.media.ic_check_borderless')).width(20).height(20).margin({ right: 14 })
      .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
  }

  @Builder
  languageCode(code: string) {
    Stack() {
      Text(code.toUpperCase().split('-').join('-\n')).width(21).height(20)
        .textAlign(TextAlign.Center).fontColor(wikiTheme.placeholder).fontWeight(FontWeight.Bold)
        .minFontSize(1).maxFontSize(10).padding({ left: 2, right: 2 })
        .border({ radius: 4, width: 1.5, color: wikiTheme.placeholder })
    }.width(24).height(24).margin({ left: 24 })
  }

  @Builder
  item(option: FilterOption, all: boolean = false) {
    Row() {
      if (option.kind === 'wiki' && option.code !== 'commons' && option.code !== 'wikidata' && !all) {
        this.languageCode(option.code)
      } else {
        if (all) {
          Blank().width(24).height(24).margin({ left: 24 })
        }
        if (option.icon) {
          Image(option.icon).width(24).height(24).margin({ left: 24 })
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
        }
      }
      Text(option.label).fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1)
        .padding({ left: 14, right: 8 })
      if (option.kind === 'wiki'
        ? (all ? this.vm.allWikisEnabled() : this.vm.wikiEnabled(option.code))
        : (all ? this.vm.allTypesEnabled() : this.vm.typeEnabled(option.code))) this.checkmark()
    }.width('100%').height(48).justifyContent(FlexAlign.Start).backgroundColor(wikiTheme.paper)
      .onClick(async () => {
        if (option.kind === 'wiki') await this.vm.toggleWiki(option.code)
        else await this.vm.toggleType(option.code)
      })
  }

  @Builder
  editLanguageItem() {
    Row() {
      Image($r('app.media.ic_mode_edit_white_24dp')).width(24).height(24).margin({ left: 24 })
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
      Text($r('app.string.notifications_filter_update_app_languages')).fontSize(16)
        .fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive).layoutWeight(1)
        .padding({ left: 14, right: 8 })
    }.width('100%').height(48).backgroundColor(wikiTheme.paper).onClick(() => this.editLanguages())
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({ title: $r('app.string.notifications_filter_label'),
          onNavigationClick: () => this.close() })
        Scroll() {
          Column() {
            FilterHeader({ title: $r('app.string.notifications_wiki_filter_header') })
            this.item(new FilterOption('', $r('app.string.notifications_all_wikis_text'), undefined, 'wiki'), true)
            ForEach(this.vm.wikiCodes, (code: string) => {
              if (code === 'commons' || code === 'wikidata') {
                this.item(new FilterOption(code, code === 'commons' ? $r('app.string.wikimedia_commons')
                  : $r('app.string.wikidata'), code === 'commons' ? $r('app.media.ic_commons_logo')
                    : $r('app.media.ic_wikidata_logo'), 'wiki'))
              } else {
                this.item(new FilterOption(code, code === 'en' ? 'English' : code, undefined, 'wiki'))
              }
            }, (code: string) => code + ':' + this.vm.wikiEnabled(code) + ':' + this.vm.revision)
            this.editLanguageItem()
            FilterHeader({ title: $r('app.string.notifications_type_filter_header') })
            this.item(new FilterOption('', $r('app.string.notifications_all_types_text')), true)
            // FOREACH-KEY: Category code, icon, and label are fixed options; revision and enabled state change in the key.
            ForEach(this.vm.categories, (option: FilterOption) => {
              this.item(option)
            }, (option: FilterOption) => option.code + ':' + this.vm.typeEnabled(option.code) + ':' + this.vm.revision)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart).scrollBar(BarState.Auto)
      }.width('100%').height('100%').padding({ bottom: 24 })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady(async (ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = ctx.pathInfo.param as NoticeFilters | undefined
        if (params) this.filters = params
        await this.vm.load(this.filters, this.getUIContext().getHostContext()!)
      })
  }
}
