import { SearchEmptyView } from '../configuration/components/SearchEmptyView/SearchEmptyView'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { WikiTopAppBarWithSearch } from '../configuration/components/WikiTopAppBarWithSearch/WikiTopAppBarWithSearch'
import { wikiTheme } from '../configuration/WikiTheme'
import { LanguageLink, LangLinksInput } from './model/LangLinksPage/LanguageLink'
import { LangLinksPageViewModel } from './viewmodel/LangLinksPageViewModel'

@Builder
export function LangLinksPageBuilder() {
  LangLinksPage()
}

@ComponentV2
export struct LangLinksPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: LangLinksPageViewModel = new LangLinksPageViewModel()

  aboutToDisappear(): void {
    this.vm.cancel()
  }

  @Builder
  languageRow(item: LanguageLink) {
    Column() {
      Text(item.localized)
        .width('100%').fontSize(16).lineHeight('24fp').fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
      if (item.canonical.length > 0) {
        Text(item.canonical).width('100%').fontSize(14).lineHeight('24fp').fontColor(wikiTheme.secondary)
      }
      Text(item.article).width('100%').fontSize(14).lineHeight('24fp').fontColor(wikiTheme.secondary)
    }
    .width('100%').padding(16).alignItems(HorizontalAlign.Start)
    .onClick(() => {
      this.getUIContext().getFocusController().clearFocus()
      this.pathStack.pop(this.vm.select(item))
    })
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBarWithSearch({
          appBarTitle: $r('app.string.langlinks_activity_title'),
          placeHolderTitle: $r('app.string.langlinks_filter_hint'),
          searchQuery: this.vm.query,
          onSearchQueryChange: (value: string) => this.vm.filter(value),
          onBackButtonClick: () => { this.pathStack.pop() }
        })
        Stack({ alignContent: Alignment.Center }) {
          if (this.vm.loading) {
            LoadingProgress().width(40).height(40).color(wikiTheme.progressive)
          } else if (this.vm.error) {
            WikiErrorView({
              errorType: this.vm.error,
              backClickListener: () => { this.pathStack.pop() },
              retryClickListener: () => this.vm.fetch()
            })
          } else if (this.vm.rows.length === 0) {
            SearchEmptyView({ emptyTexTitle: $r('app.string.langlinks_no_match') })
          } else {
            List() {
              ForEach(this.vm.rows, (item: LanguageLink) => {
                ListItem() {
                  if (item.header) {
                    Text(item.header)
                      .fontSize(14).lineHeight('24fp').fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
                      .height(56).width('100%').padding({ left: 16, right: 16, bottom: 4 })
                      .textAlign(TextAlign.Start)
                  } else {
                    this.languageRow(item)
                  }
                }
              }, (item: LanguageLink) => item.key())
            }.width('100%').height('100%').scrollBar(BarState.Off)
          }
        }.layoutWeight(1).width('100%')
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const input: LangLinksInput = (ctx.pathInfo.param as LangLinksInput) ?? {}
      this.vm.open(input)
    })
  }
}
