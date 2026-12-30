import { WikiPageTitle } from '../../configuration/components/ArticleCard/ArticleCardModels'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'
import { CategoryArgs, CategoryHistoryEntry } from '../model/CategoryPage/CategoryModels'

interface ThumbnailFields { source?: string }
interface QueryFields { pages?: CategoryPageDto[] | null }
interface ContinueFields { gcmcontinue?: string }


interface CategoryPageDto {
  title: string
  ns?: number
  description?: string
  varianttitles?: Record<string, string>
  thumbnail?: ThumbnailFields
}
interface CategoryDto {
  query?: QueryFields
  continue?: ContinueFields
}
function siteFor(title: WikiPageTitle, regenerate: boolean = false): WikiSite {
  const source = title.wikiSite.includes('.') ? WikiSite.fromUrl(title.wikiSite) : new WikiSite(title.wikiSite)
  return regenerate ? new WikiSite(source.languageCode) : source
}
function apiTitle(title: WikiPageTitle): string {
  const body = title.text.replace(/ /g, '_')
  return title.namespace && body.indexOf(':') < 0 ? `${title.namespace}:${body}` : body
}
function mapPage(page: CategoryPageDto, site: WikiSite): WikiPageTitle {
  const full = page.title
  const separator = full.indexOf(':')
  const category = page.ns === 14 || (separator >= 0 && full.substring(0, separator).toLowerCase() === 'category')
  const variant = page.varianttitles?.[site.languageCode]
  return { wikiSite: site.authority, namespace: category ? full.substring(0, separator) : undefined,
    text: full, displayText: variant && variant.length > 0 ? variant : full,
    description: page.description ?? '', thumbUrl: page.thumbnail?.source }
}

@ObservedV2
export class CategoryMembers {
  @Trace rows: WikiPageTitle[] = []
  @Trace loading: boolean = false
  @Trace error: string = ''
  @Trace completed: boolean = false
  private continuation: string = ''
  private generation: number = 0
  private title?: WikiPageTitle
  private type: string = 'page'

  reset(title: WikiPageTitle, type: string): void {
    this.generation++
    this.title = title
    this.type = type
    this.rows = []
    this.continuation = ''
    this.completed = false
    this.error = ''
    this.loading = false
    this.load()
  }
  async load(): Promise<void> {
    if (!this.title || this.loading || this.completed) return
    const generation = this.generation
    const site = siteFor(this.title, true)
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('prop', 'description|pageimages|info')
    params.set('pilicense', 'any')
    params.set('generator', 'categorymembers')
    params.set('inprop', 'varianttitles|displaytitle')
    params.set('gcmprop', 'ids|title')
    params.set('gcmtitle', apiTitle(this.title))
    params.set('gcmtype', this.type)
    params.set('gcmlimit', this.rows.length === 0 ? '30' : '10')
    if (this.continuation) params.set('gcmcontinue', this.continuation)
    this.loading = true
    this.error = ''
    try {
      const result = await new MediaWikiService(site).query(params)
      const response = JSON.parse(result.body) as CategoryDto
      if (generation !== this.generation) return
      const batch = response.query?.pages ?? []
      this.rows = this.rows.concat(batch.map((page: CategoryPageDto): WikiPageTitle => mapPage(page, site)))
      this.continuation = response.continue?.gcmcontinue ?? ''
      this.completed = this.continuation.length === 0
    } catch (error) {
      if (generation === this.generation) this.error = String(error)
    } finally {
      if (generation === this.generation) this.loading = false
    }
  }
  append(): void { if (!this.error && !this.completed) this.load() }
  stop(): void { this.generation++; this.loading = false }
}

@ObservedV2
export class CategoryPageViewModel {
  @Trace pageTitle: WikiPageTitle = { wikiSite: '', text: '' }
  @Trace showSubcategories: boolean = false
  @Trace preview?: CategoryHistoryEntry
  @Trace parentCategories: WikiPageTitle[] = []
  @Trace parentLoading: boolean = false
  @Trace parentError: string = ''
  readonly articles: CategoryMembers = new CategoryMembers()
  readonly categories: CategoryMembers = new CategoryMembers()

  open(args: CategoryArgs): void {
    if (!args.title) return
    this.pageTitle = typeof args.title === 'string' ?
      { text: args.title, wikiSite: args.wikiSite || 'en.wikipedia.org' } : args.title
    this.showSubcategories = false
    this.articles.reset(this.pageTitle, 'page')
    this.categories.reset(this.pageTitle, 'subcat')
  }
  async loadParents(): Promise<void> {
    const site = siteFor(this.pageTitle)
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('prop', 'info')
    params.set('generator', 'categories')
    params.set('inprop', 'varianttitles|displaytitle')
    params.set('gclshow', '!hidden')
    params.set('gcllimit', '500')
    params.set('titles', apiTitle(this.pageTitle))
    this.parentCategories = []
    this.parentError = ''
    this.parentLoading = true
    try {
      const response = JSON.parse((await new MediaWikiService(site).query(params)).body) as CategoryDto
      this.parentCategories = (response.query?.pages ?? []).map((page: CategoryPageDto): WikiPageTitle => mapPage(page, site))
    } catch (error) {
      this.parentError = String(error)
    } finally {
      this.parentLoading = false
    }
  }
  titleText(item: WikiPageTitle): string {
    return (item.displayText || item.text).replace(/<[^>]*>/g, '').replace(/_/g, ' ').replace(/&amp;/g, '&')
  }
  rowTitle(item: WikiPageTitle): string {
    return this.showSubcategories ? item.text.replace(/^[^:]+:/, '').replace(/_/g, ' ') : this.titleText(item)
  }
  active(): CategoryMembers { return this.showSubcategories ? this.categories : this.articles }
  select(item: WikiPageTitle): CategoryArgs | undefined {
    if (this.showSubcategories) return { title: item }
    this.preview = { title: item, source: 36 }
    return undefined
  }
  stop(): void { this.articles.stop(); this.categories.stop() }
}
