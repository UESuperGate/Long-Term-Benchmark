import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'
import { WikiTopAppBar } from '../WikiTopAppBar/WikiTopAppBar'

@ComponentV2
export struct WikiTopAppBarWithSearch {
  @Param appBarTitle: ResourceStr = ''
  @Param placeHolderTitle: ResourceStr = ''
  @Param searchQuery: string = ''
  @Event onSearchQueryChange: (value: string) => void = () => {}
  @Event onBackButtonClick: () => void = () => {}
  @Local searching: boolean = false

  @Builder
  searchIcon() {
    Image($r('app.media.outline_search_24')).width(48).height(48).padding(12)
      .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => { this.searching = true })
  }

  build() {
    Column() {
      if (this.searching) {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => {
              this.onSearchQueryChange('')
              this.searching = false
            })
          TextInput({ text: this.searchQuery, placeholder: this.placeHolderTitle }).layoutWeight(1)
            .backgroundColor(Color.Transparent).fontColor(wikiTheme.primary).defaultFocus(true)
            .onChange(this.onSearchQueryChange)
          if (this.searchQuery.length > 0) {
            Image($r('app.media.ic_close_black_24dp')).width(48).height(48).padding(12)
              .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder)).onClick(() => this.onSearchQueryChange(''))
          }
        }.height(64).width('100%').backgroundColor(wikiTheme.paper)
      } else {
        WikiTopAppBar({ title: this.appBarTitle, onNavigationClick: this.onBackButtonClick, actions: () => { this.searchIcon() } })
      }
    }
  }
}
