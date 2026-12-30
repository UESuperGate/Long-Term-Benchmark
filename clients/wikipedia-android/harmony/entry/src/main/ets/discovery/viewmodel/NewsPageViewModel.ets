import { RoutePayload } from '../../launch/RoutePayload'
import { NewsArgs, NewsLink, NewsHistory } from '../model/NewsPage/NewsModels'
import { mainShell } from '../../launch/MainShell'
import { WikiPageTitle } from '../../configuration/components/ArticleCard/ArticleCardModels'

@ObservedV2
export class NewsPageViewModel {
  @Trace story: string = ''
  @Trace links: NewsLink[] = []
  @Trace wikiSite: string = 'en'
  // STATE-UNREAD: SaveArticleSheetDialog receives selected during overlay integration.
  @Trace selected?: WikiPageTitle

  load(args: NewsArgs): void {
    if (!args || !args.item || !args.wikiSite) {
      throw new Error('NewsPage requires item and wikiSite')
    }
    this.story = this.plain(args.item.story)
    this.links = args.item.links
    this.wikiSite = args.wikiSite
  }

  plain(html: string): string {
    return html.replace(/<style[^>]*>[\s\S]*?<\/style>/gi, '').replace(/<br\s*\/?>/gi, '\n')
      .replace(/<[^>]+>/g, '').replace(/&nbsp;/g, '\u00a0').replace(/&quot;/g, '"')
      .replace(/&#39;|&apos;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&')
  }

  @Computed
  get header(): string {
    const first = this.links.find((link: NewsLink) => !!link.thumbnailUrl)
    return first?.thumbnailUrl?.replace(/\/(page\d+-)?\d+px-/, (_all: string, page: string) =>
      '/' + (page ?? '') + '960px-') ?? ''
  }

  @Computed
  get rtl(): boolean {
    return /^(ar|fa|he|ur|ps|yi|ckb|sd|ug|dv)([-.]|$)/i.test(this.wikiSite)
  }

  title(link: NewsLink): WikiPageTitle {
    return {
      wikiSite: this.wikiSite, text: link.title.replace(/_/g, ' '),
      displayText: this.plain(link.displayTitle ?? link.title.replace(/_/g, ' ')),
      description: link.description, thumbUrl: link.thumbnailUrl
    }
  }

  open(link: NewsLink, background: boolean, stack: NavPathStack, context: UIContext): void {
    const entry: NewsHistory = { title: this.title(link), source: 16 }
    const page = entry.title
    if (background) {
      mainShell.recordTab({ title: page.text, displayText: page.displayText,
        wikiSite: page.wikiSite, thumbnail: link.thumbnailUrl, description: link.description,
        historyEntry: entry }, true)
      context.getPromptAction().showToast({ message: $r('app.string.article_opened_in_background_tab') })
      return
    }
    stack.pushPathByName('PagePage', { title: page, displayText: page.displayText,
      wikiSite: page.wikiSite, thumbnail: link.thumbnailUrl, description: link.description,
      'org.wikipedia.history.historyentry': entry,
      action: 'org.wikipedia.load_in_new_tab', inNewTab: true } as RoutePayload)
  }

  save(link: NewsLink): void {
    this.selected = this.title(link)
  }
}
