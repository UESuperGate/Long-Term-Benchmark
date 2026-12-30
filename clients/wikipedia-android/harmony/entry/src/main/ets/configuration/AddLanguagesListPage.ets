import { wikiTheme } from './WikiTheme'
import { SearchEmptyView } from './components/SearchEmptyView/SearchEmptyView'
import { WikiErrorView } from './components/WikiErrorView/WikiErrorView'
import { WikiTopAppBarWithSearch } from './components/WikiTopAppBarWithSearch/WikiTopAppBarWithSearch'
import { AddLanguagesListPageViewModel } from './viewmodel/AddLanguagesListPageViewModel'
import { LanguageItem } from './model/AddLanguagesListPage/LanguageItem'
import { common } from '@kit.AbilityKit'

@Builder
export function AddLanguagesListPageBuilder() {
  AddLanguagesListPage()
}

@ComponentV2
export struct AddLanguagesListPage {
  @Local vm: AddLanguagesListPageViewModel = new AddLanguagesListPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  private reload(): void {
    this.vm.load(this.getUIContext().getHostContext()!.resourceManager,
      this.getUIContext().getHostContext() as common.UIAbilityContext)
  }

  @Builder
  languageRow(item: LanguageItem) {
    if (item.header) {
      Text(item.header)
        .fontSize(14).lineHeight(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
        .height(56).width('100%').padding({ left: 16, right: 16, bottom: 4 })
    } else {
      Column() {
        Text(item.localName)
          .fontSize(16).lineHeight(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
        Text(item.canonicalName)
          .fontSize(14).lineHeight(24).fontColor(wikiTheme.secondary).textAlign(TextAlign.Center)
      }
      .width('100%').padding(16).alignItems(HorizontalAlign.Start)
      .id(item.canonicalName)
      .onClick(() => this.vm.finish(this.pathStack,
        this.getUIContext().getHostContext() as common.UIAbilityContext, item.code))
    }
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBarWithSearch({
          appBarTitle: $r('app.string.languages_list_activity_title'),
          placeHolderTitle: $r('app.string.search_hint_search_languages'),
          searchQuery: this.vm.query,
          onSearchQueryChange: (value: string) => this.vm.search(value),
          onBackButtonClick: () => this.vm.finish(this.pathStack,
            this.getUIContext().getHostContext() as common.UIAbilityContext)
        })
        Stack() {
          if (this.vm.loading) {
            Stack({ alignContent: Alignment.BottomEnd }) {
              LoadingProgress().width(40).height(40).color(wikiTheme.progressive)
            }.width('100%').height('100%').padding(24)
          } else if (this.vm.error) {
            WikiErrorView({
              caught: this.vm.error,
              retryForGenericError: true,
              retryClickListener: () => this.reload(),
              backClickListener: () => this.vm.finish(this.pathStack,
                this.getUIContext().getHostContext() as common.UIAbilityContext)
            })
          } else if (this.vm.rows.length === 0) {
            SearchEmptyView({ emptyTexTitle: $r('app.string.langlinks_no_match') })
          } else {
            List() {
              ForEach(this.vm.rows, (item: LanguageItem) => {
                ListItem() {
                  this.languageRow(item)
                }
              }, (item: LanguageItem) => item.header ? 'header-' + item.header.id :
                item.code + ':' + item.localName + ':' + item.canonicalName)
            }.id('language_list').width('100%').height('100%').scrollBar(BarState.Off)
          }
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.reload()
    })
    .onBackPressed(() => {
      this.vm.finish(this.pathStack, this.getUIContext().getHostContext() as common.UIAbilityContext)
      return true
    })
  }
}
