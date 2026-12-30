import { wikiTheme } from '../configuration/WikiTheme'
import { common } from '@kit.AbilityKit'
import { tintFilter } from '../configuration/IconTint'
import { FilterHeader } from '../configuration/components/FilterHeader/FilterHeader'
import { LanguageRequest } from '../configuration/model/WikipediaLanguagesPage/LanguageResults'
import { PlacesFilterPageViewModel } from './viewmodel/PlacesFilterPageViewModel'

@Builder
export function PlacesFilterPageBuilder() {
  PlacesFilterPage()
}

@ComponentV2
export struct PlacesFilterPage {
  @Local private vm: PlacesFilterPageViewModel = new PlacesFilterPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  private close(): void {
    this.pathStack.pop({ langChanged: this.vm.changed(), languageCode: this.vm.selectedCode })
  }

  private editLanguages(): void {
    const request: LanguageRequest = { invokeSource: 'PLACES' }
    this.pathStack.pushPathByName('WikipediaLanguagesPage', request, () => this.vm.refreshLanguages())
  }

  @Builder
  private languageRow(code: string) {
    Column() {
      Row() {
        Stack() {
          Text(code.toUpperCase().replace('-', '-\n'))
            .width(21).height(20).fontSize(10).minFontSize(1).maxFontSize(10)
            .fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
            .fontColor(wikiTheme.primary).padding({ left: 2, right: 2 })
            .border({ width: 1, color: wikiTheme.primary })
        }.width(48).height(48).margin({ left: 14 })
        Text(this.vm.languageName(code)).fontSize(16).lineHeight(24).fontColor(wikiTheme.primary)
          .layoutWeight(1).height(46).margin({ left: 12 })
        if (this.vm.selectedCode === code) {
          Image($r('app.media.ic_baseline_radio_button_checked_24'))
            .width(48).height(48).padding(12).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.progressive))
        } else {
          Blank().width(48).height(48)
        }
      }.width('100%').height(48).onClick(() => this.vm.select(code))
      Divider().strokeWidth(0.5).color(wikiTheme.border)
    }.width('100%').backgroundColor(wikiTheme.paper)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            .onClick(() => this.close())
          Text($r('app.string.places_filter_title')).fontSize(20).fontWeight(FontWeight.Medium)
            .fontColor(wikiTheme.primary).layoutWeight(1).margin({ left: 16 })
        }.width('100%').height(56).backgroundColor(wikiTheme.background)
        Scroll() {
          Column() {
            FilterHeader({ title: $r('app.string.watchlist_filter_wiki_filter_header'), watchlist: true })
            ForEach(this.vm.codes, (code: string) => {
              this.languageRow(code)
            }, (code: string) => code + ':' + this.vm.selectedCode)
            Column() {
              Row() {
                Image($r('app.media.ic_mode_edit_white_24dp'))
                  .width(48).height(48).padding(12).margin({ left: 12, right: 4 })
                  .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
                Text($r('app.string.notifications_filter_update_app_languages'))
                  .fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive)
                  .height(48).margin({ left: 8 })
              }.width('100%').onClick(() => this.editLanguages())
              Divider().strokeWidth(0.5).color(wikiTheme.border)
            }.width('100%').backgroundColor(wikiTheme.paper)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart).scrollBar(BarState.Auto)
          .backgroundColor(wikiTheme.paper).margin({ bottom: 24 })
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor(wikiTheme.background)
      .onBackPressed(() => { this.close(); return true })
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext)
      })
  }
}
