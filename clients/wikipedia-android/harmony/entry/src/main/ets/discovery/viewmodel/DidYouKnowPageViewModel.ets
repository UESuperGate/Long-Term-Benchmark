import { RoutePayload } from '../../launch/RoutePayload'
import { WikiPageTitle } from '../../configuration/components/ArticleCard/ArticleCardModels'
import { DidYouKnowInput } from '../model/DidYouKnowPage/DidYouKnowInput'
import { CollectionStore } from '../../collection/model/CollectionStore'
import { ListArticle } from '../../collection/model/ReadingListPage/ReadingState'

@ObservedV2
export class DidYouKnowPageViewModel {
  @Trace wikiSite: string = 'en'
  @Trace items: string[] = []
  @Trace selected: WikiPageTitle = { text: '', wikiSite: 'en' }
  @Trace saved: string[] = []

  load(input: DidYouKnowInput): void {
    if (!input || !input.wikiSite || !input.did_you_know_items) {
      throw new Error('DidYouKnowPage requires wikiSite and did_you_know_items')
    }
    this.wikiSite = input.wikiSite
    this.items = input.did_you_know_items
    this.refreshSaved()
  }

  refreshSaved(): void {
    this.saved = CollectionStore.readArticles().filter((article: ListArticle) => article.lang === this.wikiSite)
      .map((article: ListArticle) => article.apiTitle)
  }

  url(title: WikiPageTitle): string {
    const site = title.wikiSite.replace(/^https?:\/\//, '').split('/')[0]
    const host = site.includes('.') ? site : site + '.wikipedia.org'
    const language = host.split('.')[0]
    const prefix = language === 'zh' ? '/' + language + '/' : '/wiki/'
    return 'https://' + host + prefix + encodeURIComponent(title.text.replace(/ /g, '_'))
  }

  open(stack: NavPathStack, title: WikiPageTitle, newTab: boolean): void {
    const history: RoutePayload = { title: title, source: 50 }
    const args: RoutePayload = {
      title: title, wikiSite: title.wikiSite, url: this.url(title), inNewTab: newTab,
      action: newTab ? 'org.wikipedia.load_in_new_tab' : 'org.wikipedia.load_in_current_tab_squash',
      'org.wikipedia.history.historyentry': history
    }
    stack.pushPathByName('PagePage', args)
  }
}
