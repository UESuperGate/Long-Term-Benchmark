import { ImageTag, TagPage, TagEditParams } from '../model/SuggestedEditsImageTagEditPage/ImageTag'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'
import { i18n } from '@kit.LocalizationKit'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { pasteboard } from '@kit.BasicServicesKit'

interface TagQuery { pages?: TagPage[]; tokens?: TagTokens }
interface TagTokens { csrftoken?: string }
interface TagEnvelope { query?: TagQuery; search?: TagSearchItem[] }
interface TagSearchItem { id: string; label: string; description?: string }
interface TagClaimValue { 'entity-type': string; id: string }
interface TagClaimData { value: TagClaimValue; type: string }
interface TagClaimSnak { snaktype: string; property: string; datavalue: TagClaimData; datatype: string }
interface TagClaim { mainsnak: TagClaimSnak; type: string; id: string; rank: string }
interface TagClaims { claims: TagClaim[] }

@ObservedV2
export class SuggestedEditsImageTagEditPageViewModel {
  @Trace loading: boolean = true
  @Trace error: string = ''
  @Trace title: string = ''
  @Trace source: ResourceStr = ''
  @Trace caption: string = ''
  @Trace tags: ImageTag[] = []
  @Trace results: ImageTag[] = []
  @Trace query: string = ''
  @Trace searched: boolean = false
  @Trace publishing: boolean = false
  @Trace success: boolean = false
  @Trace published: boolean = false
  @Trace overlay: boolean = false
  private copiedCaption?: string
  private prefs?: preferences.Preferences
  private searchTask: number = -1
  private loadTask: number = -1
  private actionTask: number = -1
  private closeTask: number = -1
  private pageId: number = 0
  private searchGeneration: number = 0
  private disposed: boolean = false
  private readonly commons = new MediaWikiService(WikiSite.fromUrl('https://commons.wikimedia.org:443'))
  private readonly wikidata = new MediaWikiService(WikiSite.fromUrl('https://www.wikidata.org:443'))

  initialize(params?: TagEditParams, context?: common.UIAbilityContext): boolean {
    if (context) this.prefs = preferences.getPreferencesSync(context, { name: `${context.applicationInfo.name}_preferences` })
    const raw = params?.imageTagPage
    let page: TagPage | undefined
    try {
      page = typeof raw === 'string' ? JSON.parse(raw) as TagPage : raw
    } catch {
      page = undefined
    }
    const info = page?.imageinfo?.[0] ?? page?.videoinfo?.[0]
    this.disposed = false
    this.title = page?.title ?? ''
    this.pageId = page?.pageid ?? 0
    this.source = info?.thumburl || page?.thumbUrl || ''
    this.caption = page?.caption || (info?.extmetadata?.ImageDescription?.value ?? '').replace(/<[^>]*>/g, '').trim()
    this.load()
    const first = this.prefs?.getSync('imageTagsOnboardingShown', true) as boolean ?? true
    if (first) {
      this.prefs?.putSync('imageTagsOnboardingShown', false)
      this.prefs?.flushSync()
    }
    return first
  }

  async load(): Promise<void> {
    this.loading = true
    this.error = ''
    try {
      if (!this.title) await this.loadRandomFile()
      const language = i18n.System.getSystemLanguage().split('-')[0]
      const response = JSON.parse((await this.commons.query(new Map<string, string>([
        ['action', 'query'], ['prop', 'entityterms'], ['meta', 'userinfo'], ['uiprop', 'editcount'],
        ['titles', this.title], [language.startsWith('test') ? 'uselang' : 'wbetlanguage', language]
      ]))).body) as TagEnvelope
      const page = response.query?.pages?.[0]
      this.pageId = page?.pageid ?? this.pageId
      if (this.disposed) return
      const terms = page?.entityterms?.label ?? []
      this.tags = terms.map((label: string) => new ImageTag('', label, ''))
      this.loading = false
    } catch {
      if (this.disposed) return
      this.loading = false
      this.error = 'network'
    }
  }

  private async loadRandomFile(): Promise<void> {
    const params = new Map<string, string>([
      ['action', 'query'], ['generator', 'random'], ['redirects', '1'], ['grnnamespace', '6'],
      ['grnlimit', '10'], ['prop', 'info|description|imageinfo|revisions|globalusage'],
      ['inprop', 'protection'], ['gunamespace', '0'],
      ['rvprop', 'ids|timestamp|flags|comment|user|content'], ['rvslots', 'mediainfo'],
      ['iiprop', 'timestamp|user|url|mime|extmetadata'], ['iilocalonly', '1'], ['iiurlwidth', '330']
    ])
    for (let batch = 0; batch < 21; batch++) {
      const response = JSON.parse((await this.commons.query(params)).body) as TagEnvelope
      const pages = response.query?.pages ?? []
      const eligible = pages.filter((page: TagPage) => page.imageinfo?.[0]?.mime === 'image/jpeg' &&
        !(page.revisions ?? []).some((revision) => revision.slots?.mediainfo?.content?.includes('P180')))
      if (eligible.length) {
        const page = eligible[eligible.length - 1]
        this.title = page.title ?? ''
        this.pageId = page.pageid ?? 0
        const info = page.imageinfo?.[0]
        this.source = (info?.thumburl ?? info?.url ?? '').replace(/\/(page\d+-)?\d+px-/, '/$1' + '960px-')
        this.caption = (info?.extmetadata?.ImageDescription?.value ?? '').replace(/<[^>]*>/g, '').trim()
        return
      }
    }
    throw new Error('No eligible file')
  }

  showZoomHint(): boolean {
    const first = this.prefs?.getSync('imageZoomTooltipShown', true) as boolean ?? true
    this.prefs?.putSync('imageZoomTooltipShown', false)
    this.prefs?.flush()
    return first
  }

  copyCaption(text: string): void {
    this.copiedCaption = text
  }

  async openSearch(): Promise<void> {
    let term = this.query
    if (this.copiedCaption !== undefined) {
      try {
        const text = (await pasteboard.getSystemPasteboard().getData()).getPrimaryText()
        if (text) term = text
      } catch {}
      this.copiedCaption = undefined
    }
    this.search(term)
  }

  search(value: string): void {
    clearTimeout(this.searchTask)
    const generation = ++this.searchGeneration
    this.query = value
    this.results = []
    this.searched = false
    if (!value.length) {
      return
    }
    this.searchTask = setTimeout(() => { this.searchRemote(value, generation) }, 500)
  }

  private async searchRemote(value: string, generation: number): Promise<void> {
    try {
      const language = i18n.System.getSystemLanguage().split('-')[0]
      const response = JSON.parse((await this.wikidata.query(new Map<string, string>([
        ['action', 'wbsearchentities'], ['type', 'item'], ['limit', '20'], ['search', value],
        ['language', language], ['uselang', language]
      ]))).body) as TagEnvelope
      if (generation !== this.searchGeneration || this.disposed) return
      this.results = (response.search ?? []).map((entry: TagSearchItem) =>
        new ImageTag(entry.id, entry.label, entry.description ?? ''))
      this.searched = true
    } catch {
      // Search failures leave typing available and do not replace current results.
    }
  }

  dismissSearch(): void {
    clearTimeout(this.searchTask)
    this.searchGeneration++
  }

  async select(item: ImageTag, checked: boolean): Promise<void> {
    let resolved = item
    if (checked && !item.wikidataId) {
      try {
        const language = i18n.System.getSystemLanguage().split('-')[0]
        const response = JSON.parse((await this.wikidata.query(new Map<string, string>([
          ['action', 'wbsearchentities'], ['type', 'item'], ['limit', '20'], ['search', item.label],
          ['language', language], ['uselang', language]
        ]))).body) as TagEnvelope
        const match = (response.search ?? []).find((entry: TagSearchItem) => entry.label === item.label)
        if (!match) return
        resolved = new ImageTag(match.id, match.label, match.description ?? '', true)
      } catch { return }
    }
    const updated = this.tags.slice()
    const i = updated.findIndex((tag: ImageTag) => item.wikidataId ?
      tag.wikidataId === item.wikidataId : tag.label === item.label)
    const tag = i < 0 ? resolved : resolved.wikidataId ? resolved : updated[i]
    updated[i < 0 ? updated.length : i] = new ImageTag(tag.wikidataId, tag.label, tag.description, checked)
    this.tags = updated
    this.dismissSearch()
  }

  hasSelection(): boolean {
    return this.tags.some((tag: ImageTag) => tag.selected)
  }

  canPublish(): boolean {
    return !this.success && this.hasSelection()
  }

  async publish(done: () => void, failed: () => void, vibrate: () => void): Promise<void> {
    if (this.publishing || !this.canPublish()) {
      return
    }
    this.tags = this.tags.filter((tag: ImageTag) => tag.selected)
    this.publishing = true
    this.overlay = true
    try {
      if (this.pageId <= 0 || this.tags.some((tag: ImageTag) => !tag.wikidataId))
        throw new Error('Missing Commons file or Wikidata entity id')
      let token = ''
      for (let attempt = 0; attempt < 3 && !token; attempt++) {
        try {
          const response = JSON.parse((await this.commons.query(new Map<string, string>([
            ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
          ]), new Map<string, string>([['Cache-Control', 'no-cache']]))).body) as TagEnvelope
          token = response.query?.tokens?.csrftoken ?? ''
          if (token.endsWith('+\\')) token = ''
        } catch {}
      }
      if (!token) throw new Error('Missing Commons edit token')
      const mediaId = `M${this.pageId}`
      const claims: TagClaim[] = this.tags.map((tag: ImageTag): TagClaim => ({
        mainsnak: { snaktype: 'value', property: 'P180', datatype: 'wikibase-item',
          datavalue: { value: { 'entity-type': 'item', id: tag.wikidataId }, type: 'wikibase-entityid' } },
        type: 'statement', id: `${mediaId}$${this.uuid()}`, rank: 'normal'
      }))
      const data: TagClaims = { claims: claims }
      const summary = `/* add-depicts: ${this.tags.map((tag: ImageTag) =>
        `${tag.wikidataId}|${tag.label.replace(/[,|]/g, '')}`).join(',')} */`
      await this.commons.postForm(new Map<string, string>([
        ['action', 'wbeditentity'], ['errorlang', 'uselang']
      ]), new Map<string, string>([
        ['id', mediaId], ['token', token], ['data', JSON.stringify(data)],
        ['summary', summary], ['matags', 'app-image-tag-add']
      ]))
      if (this.disposed) return
      this.success = true
      this.actionTask = setTimeout(() => {
        this.published = true
        vibrate()
      }, 250)
      this.closeTask = setTimeout(() => {
        this.overlay = false
        done()
      }, 1500)
    } catch {
      if (this.disposed) return
      this.overlay = false
      failed()
    }
  }

  private uuid(): string {
    const chars = 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'
    return chars.replace(/[xy]/g, (char: string) => {
      const n = Math.floor(Math.random() * 16)
      return (char === 'x' ? n : (n & 3) | 8).toString(16)
    })
  }

  dispose(): void {
    this.disposed = true
    clearTimeout(this.searchTask)
    clearTimeout(this.loadTask)
    clearTimeout(this.actionTask)
    clearTimeout(this.closeTask)
  }
}
