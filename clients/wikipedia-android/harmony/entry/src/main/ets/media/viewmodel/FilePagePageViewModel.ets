import { FilePageDetail, FilePageParams } from '../model/FilePagePage/FilePageModels'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'

interface EntitytermsFields { label?: string[] }
interface QueryFields { pages?: FilePageDto[] }


interface MetadataValue { value?: string }
interface FileInfoDto {
  thumburl?: string
  thumbwidth?: number
  thumbheight?: number
  url?: string
  mime?: string
  timestamp?: string
  user?: string
  extmetadata?: Record<string, MetadataValue>
}
interface FilePageDto {
  title?: string
  pageid?: number
  imagerepository?: string
  entityterms?: EntitytermsFields
  imageinfo?: FileInfoDto[]
  videoinfo?: FileInfoDto[]
}
interface FileResponse { query?: QueryFields }

function plain(value: string): string {
  return value.replace(/<style[^>]*>[\s\S]*?<\/style>/gi, '').replace(/<[^>]*>/g, '').trim()
}

@ObservedV2
export class FilePagePageViewModel {
  @Trace state: string = 'loading'
  @Trace params: FilePageParams = {}
  @Trace error: string = ''
  @Trace revision: number = 0

  init(params: FilePageParams): void {
    this.params = params
    this.load()
  }

  async load(): Promise<void> {
    this.revision++
    const revision = this.revision
    this.state = 'loading'
    this.error = ''
    const title = this.params.title ?? ''
    if (!title) { this.error = 'Missing file title'; this.state = 'error'; return }
    const language = this.params.languageCode ?? 'en'
    const commons = new WikiSite('commons', 'commons.wikimedia.org')
    const origin = this.params.wikiSite ? WikiSite.fromUrl(this.params.wikiSite) : new WikiSite(language)
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('prop', 'imageinfo|entityterms')
    params.set('iiprop', 'timestamp|user|url|mime|extmetadata')
    params.set('iiurlwidth', '330')
    params.set('titles', title)
    params.set('iiextmetadatalanguage', language)
    params.set('wbetlanguage', language.startsWith('test') ? 'uselang' : language)
    try {
      const commonsResult = JSON.parse((await new MediaWikiService(commons).query(params)).body) as FileResponse
      const commonsPage = commonsResult.query?.pages?.[0]
      let page = commonsPage
      let info = page?.imageinfo?.[0] ?? page?.videoinfo?.[0]
      let fromCommons = false
      if (!info) {
        params.set('prop', 'imageinfo')
        params.set('iiprop', 'timestamp|user|url|mime|metadata|extmetadata')
        params.delete('wbetlanguage')
        const fallback = JSON.parse((await new MediaWikiService(origin).query(params)).body) as FileResponse
        page = fallback.query?.pages?.[0]
        info = page?.imageinfo?.[0] ?? page?.videoinfo?.[0]
      } else {
        fromCommons = page?.imagerepository !== 'shared'
      }
      if (!info || !info.extmetadata) throw new Error('No file metadata')
      if (revision !== this.revision) return
      const metadata = info.extmetadata
      this.params = { title: this.params.title, languageCode: this.params.languageCode, wikiSite: this.params.wikiSite, allowEdit: this.params.allowEdit, isProtected: this.params.isProtected, tags: this.params.tags, error: this.params.error,
        fromCommons: fromCommons,
        displayTitle: page?.title ?? title, caption: commonsPage?.entityterms?.label?.[0] ?? '',
        thumbUrl: info.thumburl ?? '', thumbWidth: info.thumbwidth ?? 0,
        thumbHeight: info.thumbheight ?? 0, fileUrl: info.url ?? '',
        mime: info.mime ?? '*/*', uploadTimestamp: info.timestamp ?? '', uploader: info.user ?? '',
        description: plain(metadata['ImageDescription']?.value ?? ''),
        artist: plain(metadata['Artist']?.value ?? ''),
        date: plain(metadata['DateTimeOriginal']?.value ?? ''),
        credit: plain(metadata['Credit']?.value ?? ''),
        license: plain(metadata['LicenseShortName']?.value ?? ''),
        licenseUrl: metadata['LicenseUrl']?.value ?? '' }
      this.state = 'success'
    } catch (error) {
      if (revision === this.revision) { this.error = String(error); this.state = 'error' }
    }
  }

  canEdit(): boolean {
    return this.params.allowEdit !== false && this.params.fromCommons === true &&
      this.params.isProtected !== true
  }

  filename(): string {
    return (this.params.displayTitle ?? this.params.title ?? '').replace(/^[^:]+:/, '')
  }

  detailRows(): FilePageDetail[] {
    const rows: FilePageDetail[] = []
    const caption = this.params.caption ?? ''
    const description = this.params.description ?? ''
    if (!caption && !description && this.canEdit()) {
      rows.push({ title: $r('app.string.file_page_add_image_caption_button'), text: '',
        editable: true, kind: 'captionAction' })
    } else if (!caption) {
      if (description) {
        rows.push({ title: $r('app.string.description_edit_add_caption_label'), text: description,
          editable: this.canEdit(), kind: 'caption' })
      }
    } else {
      rows.push({ title: $r('app.string.suggested_edits_image_preview_dialog_caption_in_language_title'),
        text: caption, editable: this.canEdit(), kind: 'caption' })
    }
    const tags = this.params.tags ?? []
    if (tags.length === 0 && this.canEdit()) {
      rows.push({ title: $r('app.string.file_page_add_image_tags_button'), text: '',
        editable: true, kind: 'tagsAction' })
    } else if (tags.length > 0) {
      rows.push({ title: $r('app.string.suggested_edits_image_tags'), text: tags.join(', '), kind: 'tags' })
    }
    if (this.params.artist) {
      rows.push({ title: $r('app.string.suggested_edits_image_caption_summary_title_author'), text: this.params.artist })
    }
    if (this.params.date) {
      rows.push({ title: $r('app.string.suggested_edits_image_preview_dialog_date'), text: this.params.date })
    }
    if (this.params.credit) {
      rows.push({ title: $r('app.string.suggested_edits_image_caption_summary_title_source'), text: this.params.credit })
    }
    if (this.params.license) {
      rows.push({ title: $r('app.string.suggested_edits_image_preview_dialog_licensing'),
        text: this.params.license, url: this.params.licenseUrl })
    }
    rows.push({ title: $r('app.string.suggested_edits_image_preview_dialog_more_info'),
      text: '', url: this.params.fileUrl ?? '', divider: false })
    return rows
  }
}
