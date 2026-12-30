import { WikiPageTitle } from '../../configuration/components/ArticleCard/ArticleCardModels'
import { CollectionStore } from '../model/CollectionStore'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'

interface ThumbnailFields { source: string }
interface QueryFields { pages?: RandomPage[] }


interface RandomPage {
  title: string
  ns: number
  description?: string
  thumbnail?: ThumbnailFields
}

interface RandomResponse {
  query?: QueryFields
}

@ObservedV2
export class RecommendedReadingListInterestsPageViewModel {
  @Trace status: string = 'loading'
  @Trace fromSettings: boolean = false
  @Trace items: WikiPageTitle[] = []
  @Trace selected: string[] = []
  @Trace errorMessage: string = ''
  private previousItems: WikiPageTitle[] = []
  private previousSelected: string[] = []

  initialize(fromSettings: boolean): void {
    this.fromSettings = fromSettings
    this.loadItems()
  }

  async loadItems(): Promise<void> {
    this.status = 'loading'
    this.errorMessage = ''
    try {
      let saved: WikiPageTitle[] = []
      try { saved = JSON.parse(CollectionStore.getString('recommendedReadingListInterests', '[]')) as WikiPageTitle[] }
      catch (_) { saved = [] }
      const articles = CollectionStore.readArticles().filter(item => item.namespace === 0 &&
        item.apiTitle.toLowerCase() !== 'main page')
      const local: WikiPageTitle[] = [...saved]
      for (const article of articles.sort((a, b) => b.atime - a.atime).slice(0, 20)) {
        local.push({ wikiSite: article.wiki || article.lang, text: article.apiTitle,
          displayText: article.displayTitle, description: article.description, thumbUrl: article.thumbUrl })
      }
      if (local.length < 6) {
        const language = CollectionStore.getString('languageApp', 'en').split('-')[0]
        const params = new Map<string, string>()
        params.set('action', 'query')
        params.set('generator', 'random')
        params.set('grnnamespace', '0')
        params.set('grnlimit', String(6 - local.length))
        params.set('prop', 'description|pageimages')
        params.set('piprop', 'thumbnail')
        params.set('pithumbsize', '200')
        const response = await new MediaWikiService(new WikiSite(language)).query(params)
        const parsed = JSON.parse(response.body) as RandomResponse
        for (const page of parsed.query?.pages ?? []) {
          if (page.ns === 0) local.push({ wikiSite: language, text: page.title,
            description: page.description, thumbUrl: page.thumbnail?.source })
        }
      }
      const seen = new Set<string>()
      this.items = local.filter(item => {
        const key = this.key(item)
        if (seen.has(key)) return false
        seen.add(key)
        return true
      }).slice(0, 20)
      this.selected = saved.map(item => this.key(item))
      this.status = 'success'
    } catch (error) {
      this.errorMessage = String(error)
      this.status = 'error'
    }
  }

  key(item: WikiPageTitle): string {
    return item.wikiSite + ':' + item.text
  }

  isSelected(item: WikiPageTitle): boolean {
    return this.selected.includes(this.key(item))
  }

  toggle(item: WikiPageTitle): void {
    const key = this.key(item)
    this.selected = this.selected.includes(key) ? this.selected.filter((value: string) => value !== key) :
      [...this.selected, key]
  }

  count(): number {
    return this.selected.length
  }

  private lanes(): WikiPageTitle[][] {
    const lanes: WikiPageTitle[][] = [[], []]
    const heights: number[] = [0, 0]
    this.items.forEach((item: WikiPageTitle) => {
      const lane = heights[0] <= heights[1] ? 0 : 1
      lanes[lane].push(item)
      heights[lane] += 72 + (item.thumbUrl ? 108 : 0) + Math.ceil((item.description?.length ?? 0) / 26) * 20
    })
    return lanes
  }

  leftItems(): WikiPageTitle[] {
    return this.lanes()[0]
  }

  rightItems(): WikiPageTitle[] {
    return this.lanes()[1]
  }

  addSearchTitle(title: string): void {
    const found = this.items.find((item: WikiPageTitle) => item.text === title)
    const item: WikiPageTitle = found ?? { wikiSite: 'en', text: title }
    this.items = [item, ...this.items.filter((value: WikiPageTitle) => this.key(value) !== this.key(item))]
    const key = this.key(item)
    if (!this.selected.includes(key)) {
      this.selected = [...this.selected, key]
    }
  }

  randomize(): void {
    this.previousItems = [...this.items]
    this.previousSelected = [...this.selected]
    const shuffled = [...this.items]
    for (let i = shuffled.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1))
      const saved = shuffled[i]
      shuffled[i] = shuffled[j]
      shuffled[j] = saved
    }
    this.items = shuffled
    this.selected = shuffled.slice(0, 3).map((item: WikiPageTitle) => this.key(item))
  }

  restore(): void {
    this.items = [...this.previousItems]
    this.selected = [...this.previousSelected]
  }

  commitSelection(): void {
    if (this.fromSettings && this.selected.length === 0 && this.items.length > 0) {
      this.selected = [this.key(this.items[0])]
    }
    CollectionStore.setString('recommendedReadingListInterests', JSON.stringify(this.items.filter(item =>
      this.selected.includes(this.key(item)))))
  }
}
