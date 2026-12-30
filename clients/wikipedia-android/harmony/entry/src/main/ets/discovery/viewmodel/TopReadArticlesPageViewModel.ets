import { RoutePayload } from '../../launch/RoutePayload'
import { mainShell } from '../../launch/MainShell'
import { WikiPageTitle } from '../../configuration/components/ArticleCard/ArticleCardModels'
import { TopReadArgs, TopReadHistory, TopReadSummary } from '../model/TopReadArticlesPage/TopReadModels'

@ObservedV2
export class TopReadArticlesPageViewModel {
  @Trace language: string = 'en'
  @Trace date: string = this.formatDate('')
  @Trace articles: TopReadSummary[] = []
  // STATE-UNREAD: consumed by SaveArticleSheetDialog at integration.
  @Trace selected?: WikiPageTitle

  load(args: TopReadArgs): void {
    if (!args || !args.item) {
      throw new Error('TopReadArticlesPage requires item')
    }
    const card = args.item
    this.language = card.site.languageCode
    this.date = this.formatDate(card.articles.date)
    this.articles = card.articles.articles
  }

  private formatDate(value: string): string {
    const parts = value.slice(0, 10).split('-')
    const date = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]))
    const valid = date.getFullYear() === Number(parts[0]) && date.getMonth() + 1 === Number(parts[1]) &&
      date.getDate() === Number(parts[2])
    return new Intl.DateTimeFormat(undefined, { dateStyle: 'medium' }).format(valid ? date : new Date())
  }

  @Computed
  get rtl(): boolean {
    return /^(ar|fa|he|ur|ps|yi|ckb|sd|ug|dv)([-.]|$)/i.test(this.language)
  }

  title(summary: TopReadSummary): WikiPageTitle {
    const text = (summary.titles?.canonical || summary.title || '').replace(/_/g, ' ')
    const display = (summary.titles?.display || summary.displayTitle || text)
      .replace(/<[^>]+>/g, '').replace(/&nbsp;/g, '\u00a0').replace(/&quot;/g, '"')
      .replace(/&#39;|&apos;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&')
    return { wikiSite: this.language, text: text, displayText: display, description: summary.description,
      thumbUrl: summary.thumbnail?.source ?? summary.thumbnailUrl, extract: summary.extract }
  }

  open(summary: TopReadSummary, background: boolean, stack: NavPathStack, context: UIContext): void {
    const title = this.title(summary)
    const entry: TopReadHistory = { title: title, source: 22 }
    if (background) {
      mainShell.recordTab({ title: title.text, displayText: title.displayText,
        wikiSite: title.wikiSite, thumbnail: summary.thumbnailUrl,
        description: summary.description, historyEntry: entry }, true)
      context.getPromptAction().showToast({ message: $r('app.string.article_opened_in_background_tab') })
      return
    }
    stack.pushPathByName('PagePage', { title: title, displayText: title.displayText,
      wikiSite: title.wikiSite, thumbnail: summary.thumbnailUrl,
      description: summary.description, 'org.wikipedia.history.historyentry': entry,
      action: 'org.wikipedia.load_in_new_tab', inNewTab: true } as RoutePayload)
  }

  save(summary: TopReadSummary): void {
    this.selected = this.title(summary)
  }
}
