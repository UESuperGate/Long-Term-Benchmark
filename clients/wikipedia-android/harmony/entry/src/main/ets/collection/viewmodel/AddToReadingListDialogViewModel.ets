import { WikiReadingList } from '../../configuration/components/ReadingListItemView/ReadingListItemViewModels'
import { WikiPageTitle } from '../../configuration/components/ArticleCard/ArticleCardModels'

@ObservedV2
export class AddToReadingListDialogViewModel {
  @Trace lists: WikiReadingList[] = []
  @Trace draft: string = ''
  @Trace description: string = ''
  @Trace creating: boolean = false
  @Trace message: ResourceStr = ''
  @Trace target: WikiReadingList = new WikiReadingList()
  private defaultName: string = ''
  private showDefault: boolean = true

  init(lists: WikiReadingList[], showDefault: boolean, defaultName: string): void {
    // TODO(data-layer) The host supplies the Room reading-list snapshot.
    this.lists = lists.slice()
    this.showDefault = showDefault
    this.defaultName = defaultName
    if (this.visible().length === 0) this.creating = true
  }

  visible(): WikiReadingList[] {
    return this.lists.filter(l => this.showDefault || l.listTitle !== this.defaultName)
      .sort((a: WikiReadingList, b: WikiReadingList) => a.listTitle.localeCompare(b.listTitle))
  }

  duplicate(): boolean {
    return this.lists.some(l => l.listTitle === this.draft.trim())
  }

  valid(): boolean {
    return !!this.draft.trim() && !this.duplicate()
  }

  canCreate(): boolean {
    return this.lists.length < 100
  }

  canAdd(list: WikiReadingList, titles: WikiPageTitle[]): boolean {
    return list.pages.length + titles.length <= 5000
  }

  completion(list: WikiReadingList, titles: WikiPageTitle[], addedTitles: string[]): ResourceStr {
    if (addedTitles.length === 0) {
      return titles.length === 1 ?
        $r('app.string.reading_list_article_already_exists_message', list.listTitle, titles[0].displayText ?? titles[0].text) :
        $r('app.string.reading_list_articles_already_exist_message', list.listTitle)
    }
    return addedTitles.length === 1 ?
      $r('app.string.reading_list_article_added_to_named', addedTitles[0], list.listTitle) :
      $r('app.string.reading_list_articles_added_to_named', addedTitles.length, list.listTitle)
  }
}
