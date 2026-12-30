import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { FilterHeader } from '../configuration/components/FilterHeader/FilterHeader'
import { LanguageRequest } from '../configuration/model/WikipediaLanguagesPage/LanguageResults'
import { UserContribFilterOption } from './model/UserContribFilterPage/UserContribFilterOption'
import { UserContribFilterPageViewModel } from './viewmodel/UserContribFilterPageViewModel'

@Builder
export function UserContribFilterPageBuilder() {
  UserContribFilterPage()
}

@ComponentV2
export struct UserContribFilterPage {
  @Local private vm: UserContribFilterPageViewModel = new UserContribFilterPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  private close(): void {
    // UserContribFilterActivity sets RESULT_OK immediately in onCreate.
    this.pathStack.pop(this.vm.result())
  }

  private editLanguages(): void {
    const request: LanguageRequest = { invokeSource: 'USER_CONTRIB_ACTIVITY' }
    this.pathStack.pushPathByName('WikipediaLanguagesPage', request, async () => {
      await this.vm.refreshAfterLanguageSelection()
    })
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => this.close())
      Text($r('app.string.user_contrib_filter_activity_title')).fontSize(20)
        .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary).layoutWeight(1)
    }.width('100%').height(56).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private checkIcon(wiki: boolean) {
    Image(wiki ? $r('app.media.ic_baseline_radio_button_checked_24') : $r('app.media.ic_check_borderless'))
      .width(20).height(20).margin({ right: 14 }).supportSvg2(true)
      .colorFilter(tintFilter(wikiTheme.progressive))
  }

  @Builder
  private languageCode(code: string) {
    Text(code.toUpperCase().split('-').join('-\n')).width(24).height(24)
      .fontSize(10).fontWeight(FontWeight.Bold).fontColor(wikiTheme.placeholder)
      .textAlign(TextAlign.Center).border({ width: 1.5, radius: 4, color: wikiTheme.placeholder })
      .margin({ left: 24 })
  }

  @Builder
  private wikiItem(code: string) {
    Row() {
      if (code === 'commons' || code === 'wikidata') {
        Image(code === 'commons' ? $r('app.media.ic_commons_logo') : $r('app.media.ic_wikidata_logo'))
          .width(24).height(24).margin({ left: 24 }).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.placeholder))
      } else {
        this.languageCode(code)
      }
      Text(code === 'commons' ? $r('app.string.wikimedia_commons') :
        code === 'wikidata' ? $r('app.string.wikidata') : this.vm.languageTitle(code))
        .fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1)
        .padding({ left: 14, right: 8 })
      if (this.vm.languageCode === code) this.checkIcon(true)
    }.width('100%').height(48).justifyContent(FlexAlign.Start).backgroundColor(wikiTheme.paper)
      .onClick(async () => { await this.vm.selectWiki(code) })
  }

  @Builder
  private editLanguagesItem() {
    Row() {
      Image($r('app.media.ic_mode_edit_white_24dp')).width(24).height(24).margin({ left: 24 })
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
      Text($r('app.string.notifications_filter_update_app_languages'))
        .fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive)
        .layoutWeight(1).padding({ left: 14, right: 8 })
    }.width('100%').height(48).justifyContent(FlexAlign.Start)
      .backgroundColor(wikiTheme.paper).onClick(() => this.editLanguages())
  }

  @Builder
  private namespaceItem(option: UserContribFilterOption) {
    Row() {
      if (option.icon) {
        Image(option.icon).width(24).height(24).margin({ left: 24 })
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
      } else {
        Blank().width(24).height(24).margin({ left: 24 })
      }
      Text(option.title).fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1)
        .padding({ left: 14, right: 8 })
      if (option.code === -1 ? this.vm.allNamespacesEnabled() : this.vm.namespaceEnabled(option.code)) {
        this.checkIcon(false)
      }
    }.width('100%').height(48).justifyContent(FlexAlign.Start).backgroundColor(wikiTheme.paper)
      .onClick(async () => { await this.vm.toggleNamespace(option.code) })
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        Scroll() {
          Column() {
            FilterHeader({ title: $r('app.string.notifications_wiki_filter_header') })
            ForEach(this.vm.languageCodes, (code: string) => {
              this.wikiItem(code)
            }, (code: string) => code + ':' + this.vm.languageCode + ':' + this.vm.revision)
            this.wikiItem('commons')
            this.wikiItem('wikidata')
            this.editLanguagesItem()
            FilterHeader({ title: $r('app.string.user_contrib_filter_ns_header') })
            this.namespaceItem(new UserContribFilterOption(-1, $r('app.string.user_contrib_filter_all')))
            // FOREACH-KEY: Namespace code, icon, and title are fixed choices; revision and enabled state change in the key.
            ForEach(this.vm.namespaces(), (option: UserContribFilterOption) => {
              this.namespaceItem(option)
            }, (option: UserContribFilterOption) => option.code + ':' + this.vm.namespaceEnabled(option.code) + ':' + this.vm.revision)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart).scrollBar(BarState.Auto)
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onBackPressed(() => { this.close(); return true })
      .onReady(async (ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        await this.vm.load(this.getUIContext().getHostContext()!)
      })
  }
}
