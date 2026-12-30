import { GalleryMedia, GalleryParams, GalleryEditResult } from '../model/GalleryPage/GalleryMedia'
import { mainShell } from '../../launch/MainShell'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'

interface DataFields { src: string, scale?: string }
interface DataFields2 { value?: string }
interface DataFields3 { src?: string, type?: string, width?: number }
interface QueryFieldsDataFields { imageinfo?: MediaDetail[], videoinfo?: MediaDetail[] }
interface QueryFields { pages?: QueryFieldsDataFields[] }


interface MediaListItem {
  title: string
  type?: string
  showInGallery?: boolean
  srcset?: DataFields[]
}
interface MediaListResponse { items?: MediaListItem[] }
interface MediaDetail {
  thumburl?: string
  url?: string
  mime?: string
  extmetadata?: Record<string, DataFields2>
  derivatives?: DataFields3[]
}
interface MediaDetailResponse {
  query?: QueryFields
}

const sessionCounts: Map<string, number> = new Map()

@ObservedV2
export class GalleryPageViewModel {
  @Trace items: GalleryMedia[] = []
  @Trace index: number = 0
  @Trace loaded: number[] = []
  @Trace error: string = ''
  @Trace loading: boolean = false
  @Trace language: string = 'en'
  @Trace signedIn: boolean = false
  @Trace action: string = ''
  @Trace target: string = ''
  @Trace snackbar: number = 0
  @Trace resultCode: number = 0
  @Trace revision: number = 0
  params: GalleryParams = {}
  private timer: number = -1

  init(params: GalleryParams): void {
    this.params = params
    this.language = params.languageCode ?? params.languages?.[0] ?? 'en'
    this.signedIn = params.loggedIn ?? !!mainShell.accountName
    this.error = params.errorType ?? ''
    if (!this.error) {
      this.load()
    }
  }

  async load(): Promise<void> {
    this.error = ''
    this.loaded = []
    this.revision++
    const revision = this.revision
    const list: GalleryMedia[] = this.params.items?.slice() ?? []
    if (this.params.title && !this.params.items) {
      this.loading = true
      try {
        const site = this.params.wikiSite ? WikiSite.fromUrl(this.params.wikiSite) : new WikiSite(this.language)
        const path = 'page/media-list/' + encodeURIComponent(this.params.title.replace(/ /g, '_')) +
          (this.params.revision ? '/' + String(this.params.revision) : '')
        const response = JSON.parse((await new MediaWikiService(site).get(site.restUrl(path))).body) as MediaListResponse
        const candidates = (response.items ?? []).filter((item: MediaListItem) => item.showInGallery === true)
        for (const candidate of candidates) {
          const params = new Map<string, string>()
          const video = candidate.type === 'video'
          params.set('action', 'query')
          params.set('titles', candidate.title)
          params.set('prop', video ? 'videoinfo' : 'imageinfo')
          params.set(video ? 'viprop' : 'iiprop', 'timestamp|user|url|mime|metadata|extmetadata' +
            (video ? '|derivatives' : ''))
          params.set(video ? 'viurlwidth' : 'iiurlwidth', '330')
          params.set(video ? 'viextmetadatalanguage' : 'iiextmetadatalanguage', this.language)
          try {
            const detail = JSON.parse((await new MediaWikiService(site).query(params)).body) as MediaDetailResponse
            const page = detail.query?.pages?.[0]
            const media = video ? page?.videoinfo?.[0] : page?.imageinfo?.[0]
            if (!media) continue
            const fallback = candidate.srcset?.[0]?.src ?? ''
            const source = media.thumburl ?? (fallback.startsWith('//') ? 'https:' + fallback : fallback)
            const metadata = media.extmetadata
            list.push({ title: candidate.title, thumbUrl: source, originalUrl: media.url,
              mime: media.mime, videoUrl: video ? media.derivatives?.[0]?.src : undefined,
              description: metadata?.['ImageDescription']?.value ?? '',
              artist: metadata?.['Artist']?.value ?? '',
              credit: metadata?.['Credit']?.value ?? '',
              licenseName: metadata?.['LicenseShortName']?.value ?? '',
              licenseUrl: metadata?.['LicenseUrl']?.value ?? '',
              commons: source.includes('/commons/') })
          } catch (error) { this.error = String(error) }
        }
      } catch (error) {
        this.error = String(error)
      }
      if (revision !== this.revision) return
    }
    const name = this.params.filename ?? ''
    let index = this.params.pagerIndex ?? 0
    if (name && this.params.pagerIndex === undefined) {
      index = list.findIndex(item => item.title.replace(/^[^:]+:/, '') === name.replace(/^[^:]+:/, ''))
      if (index < 0) {
        list.unshift({ title: name, thumbUrl: this.params.imageUrl || this.params.transitionSrc || $r('app.media.globe'),
          description: name.replace(/^[^:]+:/, '') })
        index = 0
      }
    }
    this.items = list
    this.index = index >= 0 && index < list.length ? index : 0
    this.loading = list.length > 0
  }

  current(): GalleryMedia {
    return this.items[this.index] ?? { title: '', thumbUrl: $r('app.media.globe'), metadataMissing: true }
  }

  source(item: GalleryMedia): ResourceStr {
    if (item.mime?.includes('gif') && item.originalUrl) {
      return item.originalUrl
    }
    return item.localizedSvg ?? item.thumbUrl
  }

  ready(position: number): void {
    if (!this.loaded.includes(position)) {
      this.loaded = this.loaded.concat(position)
    }
    if (this.index === position) {
      this.loading = false
    }
  }

  change(position: number): void {
    this.index = position
    this.loading = !this.loaded.includes(position)
  }

  description(): string {
    return (this.current().captions?.[this.language] ?? this.current().description ?? '').trim()
  }

  canEdit(): boolean {
    const item = this.current()
    return this.signedIn && !item.metadataMissing && (item.commons === true ||
      (typeof item.thumbUrl === 'string' && item.thumbUrl.includes('/commons/')))
  }

  translation(): string {
    return this.params.languages?.find(code => this.current().captions?.[code] === undefined) ?? ''
  }

  languageName(code: string): string {
    return this.params.languageNames?.[code] ?? code
  }

  suggestion(): string {
    if (!this.canEdit() || this.current().protectedPage) {
      return ''
    }
    if (this.current().captions?.[this.language] === undefined) {
      return 'ADD_CAPTION'
    }
    if (!this.current().tagsCount) {
      return 'ADD_IMAGE_TAGS'
    }
    return this.translation() ? 'TRANSLATE_CAPTION' : ''
  }

  license(): string {
    const names: string[] = [(this.current().licenseName ?? '').toLowerCase(),
      (this.current().licenseShortName ?? '').toLowerCase()]
    if (names.some(name => name.startsWith('pd'))) {
      return 'pd'
    }
    if (names.some(name => name.replace(/-/g, '').startsWith('ccbysa'))) {
      return 'by'
    }
    return names.some(name => name.startsWith('cc')) ? 'cc' : 'cite'
  }

  edited(result: GalleryEditResult, requested: string, target: string): void {
    if (!result || result.resultCode === 0) {
      return
    }
    this.action = result.intentExtraAction ?? result.action ?? requested
    this.target = target
    this.resultCode = this.action === 'ADD_IMAGE_TAGS' ? 3 : 2
    // TODO(data-layer) Refresh entity captions and depicts claims from Commons on return.
    const item = this.current()
    if (this.resultCode === 3) {
      item.tagsCount = (item.tagsCount ?? 0) + 1
    } else if (result.caption !== undefined) {
      const captions: Record<string, string> = item.captions ?? {}
      captions[target] = result.caption
      item.captions = captions
    }
    this.items = this.items.slice()
    this.snackbar = 1
    this.schedule()
  }

  schedule(): void {
    this.stop()
    this.timer = setTimeout(() => this.advance(), 4000)
  }

  advance(): void {
    this.stop()
    const count = sessionCounts.get(this.action) ?? 0
    if (this.snackbar === 1 && count < 2) {
      sessionCounts.set(this.action, count + 1)
      this.snackbar = 2
      this.schedule()
    } else {
      this.snackbar = 0
    }
  }

  stop(): void {
    clearTimeout(this.timer)
  }
}
