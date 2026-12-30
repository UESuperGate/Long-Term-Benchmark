import { PlacesArgs, PlacesArticle, PlacesLocation } from '../model/PlacesPage/PlacesModels'
import { ArticleInput } from '../../reader/model/PagePage/Article'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'

interface ThumbnailFields { source?: string }
interface DataFields { lat: number, lon: number }
interface QueryFields { pages?: GeoPage[] }


interface GeoPage {
  pageid: number
  title: string
  description?: string
  varianttitles?: Record<string, string>
  thumbnail?: ThumbnailFields
  coordinates?: DataFields[]
}
interface GeoResponse { query?: QueryFields }

@ObservedV2
export class PlacesPageViewModel {
  @Trace showMap: boolean = true
  @Trace pages: PlacesArticle[] = []
  @Trace selected?: PlacesArticle
  @Trace searchText: string = ''
  @Trace languageCode: string = 'en'
  @Trace tabCount: number = 0
  @Trace center: PlacesLocation = { latitude: 0, longitude: 0 }
  @Trace zoom: number = 15
  // STATE-UNREAD: LinkPreviewDialog is mounted by the integration step.
  @Trace showPreview: boolean = false
  @Trace showSave: boolean = false
  // STATE-UNREAD: The shared long-press overlay is mounted by the integration step.
  @Trace showLongPressMenu: boolean = false
  @Trace error: string = ''
  private requestId: number = 0

  load(args?: PlacesArgs): void {
    if (!args) return
    this.languageCode = args.languageCode ?? this.languageCode
    this.tabCount = args.tabCount ?? this.tabCount
    if (args.pages) this.setPages(args.pages)
    if (args.location) this.center = args.location
    if (args.title) this.searchText = args.title
    const match = this.pages.find((page: PlacesArticle) => page.displayText === args.title)
    if (match) this.selected = match
  }

  setPages(pages: PlacesArticle[]): void {
    this.pages = pages
  }

  select(page: PlacesArticle): void {
    this.selected = page
    this.searchText = page.displayText
    this.showPreview = true
  }

  clearSearch(): void {
    this.selected = undefined
    this.searchText = ''
    this.showPreview = false
  }

  changeLanguage(code: string): void {
    this.languageCode = code
    this.pages = []
    this.clearSearch()
  }

  async fetchNearby(radius: number = 10000): Promise<void> {
    const requestId = ++this.requestId
    const site = new WikiSite(this.languageCode)
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('generator', 'geosearch')
    params.set('prop', 'coordinates|description|pageimages|info')
    params.set('inprop', 'varianttitles|displaytitle')
    params.set('pilicense', 'any')
    params.set('ggscoord', String(this.center.latitude) + '|' + String(this.center.longitude))
    params.set('ggsradius', String(Math.max(10, Math.min(10000, Math.round(radius)))))
    params.set('ggslimit', '75')
    params.set('colimit', '75')
    try {
      const response = JSON.parse((await new MediaWikiService(site).query(params)).body) as GeoResponse
      if (requestId !== this.requestId) return
      const pages: PlacesArticle[] = []
      for (const item of response.query?.pages ?? []) {
        const location = item.coordinates?.[0]
        if (!location) continue
        pages.push({ pageId: item.pageid, title: item.title,
          displayText: item.varianttitles?.[this.languageCode] ?? item.title,
          description: item.description ?? '', thumbnailUrl: item.thumbnail?.source,
          latitude: location.lat, longitude: location.lon, wikiSite: site.authority })
      }
      this.pages = pages
      this.error = ''
    } catch (error) {
      if (requestId === this.requestId) this.error = String(error)
    }
  }

  pageArgs(page: PlacesArticle): ArticleInput {
    return {
      title: page.title, displayText: page.displayText, description: page.description,
      thumbnail: page.thumbnailUrl ?? '', wikiSite: page.wikiSite, source: 'places'
    }
  }
}
