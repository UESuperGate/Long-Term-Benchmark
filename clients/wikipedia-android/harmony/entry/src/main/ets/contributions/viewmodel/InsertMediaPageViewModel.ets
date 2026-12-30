import { InsertMediaImage, InsertMediaResult } from '../model/InsertMediaPage/InsertMediaImage'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'

interface ExtmetadataFieldsImageDescriptionFields { value?: string }
interface ExtmetadataFields { ImageDescription?: ExtmetadataFieldsImageDescriptionFields }
interface QueryFields { pages?: ImagePage[] }
interface ContinueFields { gsroffset?: number }


interface ImageInfo { thumburl?: string; url?: string; extmetadata?: ExtmetadataFields }
interface ImagePage { title?: string; index?: number; imageinfo?: ImageInfo[] }
interface ImageSearch { query?: QueryFields; continue?: ContinueFields }

@ObservedV2
export class InsertMediaPageViewModel {
  @Trace query: string = ''
  @Trace originalQuery: string = ''
  @Trace invokeSource: string = ''
  @Trace images: InsertMediaImage[] = []
  @Trace selected: InsertMediaImage | undefined = undefined
  @Trace screen: string = 'search'
  @Trace loading: boolean = false
  @Trace searchEditing: boolean = false
  @Trace caption: string = ''
  @Trace alt: string = ''
  @Trace imagePosition: string = 'img_right'
  @Trace imageType: string = 'img_thumbnail'
  @Trace imageSize: string = '220x124'
  @Trace customSize: boolean = false
  @Trace customWidth: string = '220'
  @Trace customHeight: string = '124'
  @Trace hasMore: boolean = false
  @Trace error: boolean = false
  private offset: number = 0
  private generation: number = 0
  private language: string = 'en'

  initialize(params: Record<string, string>): void {
    this.query = (params.searchQuery ?? params.pageTitle ?? '').replaceAll('_', ' ').replace(/<[^>]*>/g, '')
    this.originalQuery = this.query
    this.language = params.wikiSite ?? 'en'
    this.invokeSource = params.invokeSource ?? ''
    this.caption = params.resultImageCaption ?? ''
    this.alt = params.resultImageAlt ?? ''
    this.imagePosition = params.resultImagePos ?? (/^(ar|he|fa|ur|yi)(-|$)/.test(this.language) ? 'img_left' : 'img_right')
    this.imageType = params.resultImageType ?? 'img_thumbnail'
    this.imageSize = params.resultImageSize ?? '220x124'
    const parts = this.imageSize.split('x')
    this.customWidth = parts[0] ?? '220'
    this.customHeight = parts[1] ?? '124'
    this.customSize = this.imageSize !== '220x124'
    const title = params.imageTitle ?? ''
    if (title) {
      this.selected = { title: title, description: '' }
      if (this.invokeSource === 'EDIT_ADD_IMAGE') { this.screen = 'settings' }
    }
    if (this.screen === 'search') void this.search()
  }

  choose(image: InsertMediaImage): void {
    this.selected = this.selected?.title === image.title ? undefined : image
  }

  changeQuery(query: string): void {
    this.query = query.length ? query : this.originalQuery
    void this.search()
  }

  async search(): Promise<void> {
    this.generation++
    this.loading = false
    this.offset = 0
    this.images = []
    this.hasMore = true
    this.error = false
    await this.loadMore()
  }

  async loadMore(): Promise<void> {
    if (!this.hasMore || this.loading) return
    const generation = this.generation
    this.loading = true
    try {
      const params = new Map<string, string>()
      params.set('action', 'query')
      params.set('generator', 'search')
      params.set('gsrnamespace', '6')
      params.set('prop', 'imageinfo')
      params.set('iiprop', 'extmetadata|url')
      params.set('iiurlwidth', '330')
      params.set('gsrsearch', this.query)
      params.set('gsrlimit', '10')
      if (this.offset > 0) params.set('gsroffset', this.offset.toString())
      const site = new WikiSite('en', 'commons.wikimedia.org')
      const body = JSON.parse((await new MediaWikiService(site).query(params)).body) as ImageSearch
      if (generation !== this.generation) return
      const pages = (body.query?.pages ?? []).sort((a: ImagePage, b: ImagePage) => (a.index ?? 0) - (b.index ?? 0))
      this.images = this.images.concat(pages.filter((page: ImagePage) => !!page.imageinfo?.[0])
        .map((page: ImagePage): InsertMediaImage => ({
          title: page.title ?? '',
          thumbnail: page.imageinfo?.[0].thumburl ?? page.imageinfo?.[0].url,
          description: (page.imageinfo?.[0].extmetadata?.ImageDescription?.value ?? '').replace(/<[^>]*>/g, '')
        })))
      this.offset = body.continue?.gsroffset ?? 0
      this.hasMore = this.offset > 0
    } catch (failure) {
      if (generation === this.generation) this.error = true
      console.error(`Commons image search failed: ${failure}`)
    } finally {
      if (generation === this.generation) {
        this.loading = false
        if (!this.error && this.hasMore && this.images.length === 0) void this.loadMore()
      }
    }
  }

  setWrapping(enabled: boolean): void {
    this.imagePosition = enabled ? 'img_right' : 'img_none'
  }

  setCustomSize(enabled: boolean): void {
    this.customSize = enabled
    if (!enabled) {
      this.imageSize = '220x124'
      this.customWidth = '220'
      this.customHeight = '124'
    }
  }

  saveCustomSize(): void {
    if (this.customSize) { this.imageSize = this.customWidth + 'x' + this.customHeight }
  }

  result(): InsertMediaResult | undefined {
    if (!this.selected) { return undefined }
    return {
      extraImageTitle: this.selected.title,
      resultImageCaption: this.caption.trim(),
      resultImageAlt: this.alt.trim(),
      resultImageType: this.imageType,
      resultImagePos: this.imagePosition,
      resultImageSize: this.imageSize
    }
  }
}
