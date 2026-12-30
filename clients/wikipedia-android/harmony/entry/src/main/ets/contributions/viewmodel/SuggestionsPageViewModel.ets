import { Suggestion, SuggestionParams, SuggestionPatrolCandidate, PatrolDiffLine } from '../model/SuggestionsPage/Suggestion'
import { MediaWikiService, MediaWikiError } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { mainShell } from '../../launch/MainShell'
import { i18n } from '@kit.LocalizationKit'

interface TagClaimValue { 'entity-type': string; id: string }
interface TagClaimData { value: TagClaimValue; type: string }
interface TagClaimSnak { snaktype: string; property: string; datavalue: TagClaimData; datatype: string }
interface TagClaim { mainsnak: TagClaimSnak; type: string; id: string; rank: string }
interface TagClaims { claims: TagClaim[] }
interface EntitytermsFields { label?: string[] }
interface PagepropsFields { wikibase_item?: string }
interface OresscoresFieldsDamagingFields { true?: number }
interface OresscoresFieldsGoodfaithFields { true?: number }
interface OresscoresFields { damaging?: OresscoresFieldsDamagingFields; goodfaith?: OresscoresFieldsGoodfaithFields }
interface UserinfoFields { rights?: string[]; name?: string }
interface QueryFieldsTokensFields { csrftoken?: string }
interface QueryFields { tokens?: QueryFieldsTokensFields }
interface QueryFields2TokensFields { csrftoken?: string; rollbacktoken?: string; watchtoken?: string }
interface QueryFields2 { tokens?: QueryFields2TokensFields }
interface QueryFields3 { allmessages?: PatrolMessage[] }


interface SuggestionPageData {
  title: string
  pageid?: number
  description?: string
  imageinfo?: SuggestionImageInfo[]
  growthimagesuggestiondata?: RecommendationData
  lastrevid?: number
  watched?: boolean
  revisions?: PatrolRevision[]
  entityterms?: EntitytermsFields
  pageprops?: PagepropsFields
}
interface WikidataLangValue { value?: string }
interface WikidataSitelink { title?: string }
interface WikidataEntity { descriptions?: Record<string, WikidataLangValue>;
  sitelinks?: Record<string, WikidataSitelink> }
interface WikidataEntities { entities?: Record<string, WikidataEntity> }
interface PatrolRevision { revid: number; user?: string; timestamp?: string; size?: number; comment?: string;
  oresscores?: OresscoresFields }
interface PatrolDiff { diff?: PatrolDiffLine[]; source?: string }
interface RecommendationData { images?: RecommendationImage[] }
interface RecommendationImage {
  image?: string
  displayFilename?: string
  source?: string
  projects?: string[]
  metadata?: RecommendationMetadata
}
interface RecommendationMetadata { thumbUrl?: string; description?: string; caption?: string; reason?: string }
interface SuggestionImageInfo { thumburl?: string; url?: string; extmetadata?: SuggestionMetadata }
interface SuggestionMetadata { ImageDescription?: SuggestionMetadataValue }
interface SuggestionMetadataValue { value?: string }
interface SuggestionQuery { pages?: SuggestionPageData[]; recentchanges?: SuggestionChange[];
  userinfo?: UserinfoFields }
interface SuggestionChange { title: string; revid: number; pageid: number; user: string; timestamp: string }
interface SuggestionResponse { query?: SuggestionQuery }
interface SummaryImage { source?: string }
interface SuggestionSummary { title?: string; extract?: string; thumbnail?: SummaryImage; description?: string }
interface RecommendationResponse { query?: SuggestionQuery }
interface EntitySearchItem { id: string; label: string; description?: string }
interface EntitySearchResponse { search?: EntitySearchItem[] }
interface TokenEnvelope { query?: QueryFields }
interface PatrolTokenEnvelope { query?: QueryFields2 }
interface PatrolMessagesEnvelope { query?: QueryFields3 }
interface PatrolMessage { name?: string; content?: string }
interface WatchResult { watched?: boolean }
interface WatchEnvelope { watch?: WatchResult[] }

let survey: boolean = true

@ObservedV2
export class SuggestionsPageViewModel {
  @Trace action: string = ''
  @Trace items: Suggestion[] = []
  @Trace index: number = 0
  @Trace languages: string[] = []
  @Trace from: number = 0
  @Trace to: number = 1
  @Trace loggedIn: boolean = true
  @Trace rollback: boolean = true
  @Trace search: string = ''
  @Trace reasons: number[] = []
  @Trace publishing: number = 0
  @Trace text: string = ''
  started: number = 0
  private generation: number = 0
  private fetching: Set<string> = new Set<string>()
  private searchGeneration: number = 0
  private tagIds: Map<string, string> = new Map<string, string>()
  private prefs?: preferences.Preferences
  onCardReady?: () => void
  private disposed: boolean = false
  private publishTimer: number = -1
  private patrolCandidates: SuggestionPatrolCandidate[] = []
  private patrolLanguage: string = ''
  readonly rejectionLabels: Resource[] = [
    $r('app.string.image_recommendation_reject_not_relevant'), $r('app.string.image_recommendation_reject_no_info'),
    $r('app.string.image_recommendation_reject_offensive'), $r('app.string.image_recommendation_reject_low_quality'),
    $r('app.string.image_recommendation_reject_dont_know'), $r('app.string.image_recommendation_reject_other')
  ]
  @Trace labels: string[] = []
  @Trace authors: string[] = []
  @Trace dates: string[] = []

  initialize(params?: SuggestionParams, context?: common.UIAbilityContext): string {
    this.disposed = false
    if (context) this.prefs = preferences.getPreferencesSync(context, { name: `${context.applicationInfo.name}_preferences` })
    const supplied = params?.intentAction
    const actions = ['ADD_DESCRIPTION', 'TRANSLATE_DESCRIPTION', 'ADD_CAPTION',
      'TRANSLATE_CAPTION', 'ADD_IMAGE_TAGS', 'IMAGE_RECOMMENDATIONS', 'VANDALISM_PATROL']
    this.action = typeof supplied === 'string' && actions.includes(supplied) ? supplied : ''
    const configured = (this.prefs?.getSync('languageApp', '') as string ?? '').split(',')
      .filter((code: string) => !!code)
    this.languages = params?.languages ?? (configured.length ? configured : [i18n.System.getSystemLanguage().split('-')[0]])
    this.loggedIn = params?.loggedIn ?? !!(mainShell.accountName || MediaWikiService.sessionUserName())
    this.rollback = params?.rollbackRights ?? false
    this.patrolCandidates = params?.candidates ?? []
    this.patrolLanguage = params?.langCode ?? ''
    this.reset()
    if (this.action && params?.state) this.items[0].state = params.state
    if (this.tags() && (this.prefs?.getSync('imageTagsOnboardingShown', true) as boolean ?? true)) {
      return 'SuggestedEditsImageTagsOnboardingPage'
    }
    if (this.recs() && !(this.prefs?.getSync('seImageRecsOnboardingShown', false) as boolean ?? false)) {
      return 'SuggestedEditsImageRecsOnboardingPage'
    }
    return ''
  }

  reset(): void {
    this.generation++
    this.fetching.clear()
    this.index = 0
    if (!this.action) {
      const error = this.loadingCard()
      error.state = 'error'
      this.items = [error]
      return
    }
    this.items = [this.loadingCard(), this.loadingCard(), this.loadingCard()]
    this.started = Date.now()
    for (let i = 0; i < 3; i++) this.fetchCard(i, this.generation)
  }

  dispose(): void {
    this.disposed = true
    this.generation++
    this.searchGeneration++
    clearTimeout(this.publishTimer)
  }

  private loadingCard(): Suggestion {
    const card = new Suggestion('', $r('app.media.ic_image_tags_onboarding_light'), '', '', '', [])
    card.state = 'loading'
    return card
  }

  languageCode(): string {
    if (this.patrol() && this.patrolLanguage) return this.patrolLanguage
    return this.codeAt(this.from)
  }

  codeAt(index: number): string {
    const value = this.languages[index] ?? ''
    const known: Map<string, string> = new Map<string, string>([
      ['English', 'en'], ['Español', 'es'], ['Deutsch', 'de'], ['Français', 'fr'], ['中文', 'zh']
    ])
    return known.get(value) ?? value.toLowerCase().split('-')[0]
  }

  private async fetchCard(index: number, generation: number): Promise<void> {
    const requestId = `${generation}:${index}`
    if (this.fetching.has(requestId)) return
    this.fetching.add(requestId)
    try {
      const language = this.languageCode()
      const site = this.tags() || this.caption() ? WikiSite.fromUrl('https://commons.wikimedia.org:443') :
        new WikiSite(language)
      const api = new MediaWikiService(site)
      let params: Map<string, string>
      if (this.recs()) {
        params = new Map<string, string>([['action', 'query'], ['generator', 'search'],
          ['gsrsearch', 'hasrecommendation:image'], ['gsrnamespace', '0'], ['gsrsort', 'random'],
          ['prop', 'growthimagesuggestiondata|revisions|pageimages'], ['pilicense', 'any'],
          ['rvprop', 'ids|timestamp|flags|comment|user|content'], ['rvslots', 'main'], ['rvsection', '0'],
          ['gsrlimit', '10']])
      } else if (this.patrol()) {
        params = new Map<string, string>([['action', 'query'], ['list', 'recentchanges'],
          ['rcprop', 'title|timestamp|ids|oresscores|sizes|tags|user|parsedcomment|comment|flags'],
          ['rcnamespace', '0'], ['rctype', 'edit|new'], ['rclimit', '10']])
      } else if (this.tags() || this.caption()) {
        params = new Map<string, string>([['action', 'query'], ['generator', 'random'], ['redirects', '1'],
          ['grnnamespace', '6'], ['grnlimit', '10'], ['prop', 'info|description|imageinfo|revisions|globalusage'],
          ['inprop', 'protection'], ['gunamespace', '0'],
          ['rvprop', 'ids|timestamp|flags|comment|user|content'], ['rvslots', 'mediainfo'],
          ['iiprop', 'timestamp|user|url|mime|extmetadata'], ['iilocalonly', '1'], ['iiurlwidth', '330']])
      } else {
        params = new Map<string, string>([['action', 'query'], ['generator', 'random'], ['redirects', '1'],
          ['grnnamespace', '0'], ['grnlimit', '50'], ['prop', 'pageprops|description|info'],
          ['inprop', 'protection']])
      }
      const response = this.patrol() && this.patrolCandidates[index] ? {} as SuggestionResponse :
        JSON.parse((await api.query(params)).body) as SuggestionResponse
      const page = this.patrol() ? undefined : response.query?.pages?.[index]
      const selected = this.patrolCandidates[index]
      const change: SuggestionChange | undefined = selected ? { title: selected.title, revid: selected.curRev, pageid: selected.pageid,
        user: selected.user, timestamp: `${selected.date} ${selected.time}` } : response.query?.recentchanges?.[index]
      if (this.recs() && !page) {
        const empty = this.loadingCard()
        empty.state = 'empty'
        if (generation === this.generation) this.items = this.items.map((item: Suggestion, i: number) => i === index ? empty : item)
        return
      }
      if (!page && !change) throw new Error('No candidate')
      const title = page?.title ?? change?.title ?? ''
      let image: ResourceStr = $r('app.media.ic_image_tags_onboarding_light')
      let extract = page?.description ?? ''
      let caption = page?.imageinfo?.[0]?.extmetadata?.ImageDescription?.value ?? ''
      let filename = title.startsWith('File:') ? title.substring(5) : ''
      const recommended = page?.growthimagesuggestiondata?.images?.[0]
      if (this.recs()) {
        if (!recommended?.image) throw new Error('No image recommendation')
        filename = recommended.image
        image = recommended.metadata?.thumbUrl ?? image
        caption = recommended.metadata?.caption?.trim() || (recommended.metadata?.description ?? '')
      }
      if (page?.imageinfo?.[0]?.thumburl || page?.imageinfo?.[0]?.url) {
        image = page.imageinfo[0].thumburl ?? page.imageinfo[0].url ?? image
      }
      if (!this.tags() && !this.caption() && !this.patrol()) {
        const summary = JSON.parse((await api.get(site.restUrl(`page/summary/${encodeURIComponent(title.replace(/ /g, '_'))}`))).body) as SuggestionSummary
        extract = summary.extract ?? extract
        caption = summary.description ?? caption
        image = summary.thumbnail?.source ?? image
      }
      if (generation !== this.generation || this.disposed) return
      const card = new Suggestion(title, image, caption.replace(/<[^>]*>/g, '').trim(), filename, extract, [])
      if (this.translates() && !this.caption() && page?.pageprops?.wikibase_item) {
        const itemId = page.pageprops.wikibase_item
        const sourceLanguage = this.codeAt(this.from)
        const targetLanguage = this.codeAt(this.to)
        const sourceDb = new WikiSite(sourceLanguage).dbName()
        const targetDb = new WikiSite(targetLanguage).dbName()
        const result = JSON.parse((await new MediaWikiService(WikiSite.fromUrl('https://www.wikidata.org:443'))
          .query(new Map<string, string>([['action', 'wbgetentities'], ['props', 'descriptions|labels|sitelinks'],
            ['ids', itemId], ['languages', `${sourceLanguage}|${targetLanguage}`],
            ['sitefilter', `${sourceDb}|${targetDb}`]]))).body) as WikidataEntities
        const entity = result.entities?.[itemId]
        card.caption = entity?.descriptions?.[sourceLanguage]?.value ?? card.caption
        card.targetDescription = entity?.descriptions?.[targetLanguage]?.value ?? ''
        card.targetTitle = entity?.sitelinks?.[targetDb]?.title ?? ''
      }
      if (index === this.index) {
        card.startedAt = Date.now()
        this.started = card.startedAt
      }
      card.pageId = page?.pageid ?? 0
      card.source = recommended?.source ?? ''
      card.projects = recommended?.projects ?? []
      card.reason = recommended?.metadata?.reason ?? ''
      if (this.tags()) {
        const terms = JSON.parse((await api.query(new Map<string, string>([
          ['action', 'query'], ['prop', 'entityterms'], ['meta', 'userinfo'], ['uiprop', 'editcount'],
          ['titles', title], ['wbetlanguage', language]
        ]))).body) as SuggestionResponse
        card.tags = terms.query?.pages?.[0]?.entityterms?.label ?? []
      }
      if (change) {
        card.revisionId = change.revid
        card.author = change.user
        card.timestamp = change.timestamp
        card.pageId = change.pageid
        await this.loadPatrolCard(card, site, change.revid, 'older')
      }
      this.items = this.items.map((item: Suggestion, i: number) => i === index ? card : item)
      if (index === this.index) this.onCardReady?.()
    } catch {
      if (generation !== this.generation || this.disposed) return
      const card = this.loadingCard()
      card.state = 'error'
      this.items = this.items.map((item: Suggestion, i: number) => i === index ? card : item)
    } finally {
      this.fetching.delete(requestId)
    }
  }

  private async loadPatrolCard(card: Suggestion, site: WikiSite, revisionId: number,
    direction: string): Promise<void> {
    const api = new MediaWikiService(site)
    const params = new Map<string, string>([['action', 'query'], ['prop', 'info|revisions'],
      ['rvslots', 'main'], ['rvprop', 'ids|timestamp|size|flags|comment|parsedcomment|user|oresscores'],
      ['rvdir', direction], ['pageids', `${card.pageId}`], ['rvlimit', '2'], ['rvstartid', `${revisionId}`]])
    if (direction === 'older') {
      params.set('inprop', 'watched')
      params.set('meta', 'userinfo')
      params.set('uiprop', 'rights|editcount')
    }
    const response = JSON.parse((await api.query(params)).body) as SuggestionResponse
    const page = response.query?.pages?.[0]
    if (response.query?.userinfo) {
      this.loggedIn = !!response.query.userinfo.name || !!(mainShell.accountName || MediaWikiService.sessionUserName())
      this.rollback = (response.query.userinfo.rights ?? []).includes('rollback')
    }
    const revisions = page?.revisions ?? []
    if (!page || !revisions.length) throw new Error('No revision')
    const newer = direction === 'older' ? revisions[0] : revisions[revisions.length - 1]
    const older = direction === 'older' ? revisions[1] : revisions[0]
    card.revisionId = newer.revid
    card.previousRevisionId = older?.revid === newer.revid ? 0 : older?.revid ?? 0
    card.latestRevisionId = page.lastrevid ?? newer.revid
    card.watched = page.watched ?? card.watched
    card.byteDifference = (newer.size ?? 0) - (card.previousRevisionId ? older?.size ?? 0 : 0)
    card.damageScore = newer.oresscores?.damaging?.true ?? -1
    card.intentScore = newer.oresscores?.goodfaith?.true ?? -1
    card.author = newer.user ?? ''
    card.timestamp = newer.timestamp ?? ''
    card.previousAuthor = card.previousRevisionId ? older?.user ?? '' : ''
    card.previousTimestamp = card.previousRevisionId ? older?.timestamp ?? '' : ''
    card.revision = card.previousRevisionId ? 1 : 0
    this.authors = [card.previousAuthor, card.author]
    this.dates = [card.previousTimestamp, card.timestamp]
    try {
      if (card.previousRevisionId) {
        const diff = JSON.parse((await api.get(site.coreRestUrl(
          `v1/revision/${card.previousRevisionId}/compare/${card.revisionId}`))).body) as PatrolDiff
        card.diffLines = diff.diff ?? []
      } else {
        const version = JSON.parse((await api.get(site.coreRestUrl(`v1/revision/${card.revisionId}`))).body) as PatrolDiff
        card.diffLines = [{ type: 1, lineNumber: 1, text: version.source ?? '' }]
      }
      card.extract = card.diffLines.filter((line: PatrolDiffLine) => line.type === 1 || line.type === 3 || line.type === 5)
        .map((line: PatrolDiffLine) => line.text).join('\n')
      card.caption = card.diffLines.filter((line: PatrolDiffLine) => line.type === 2 || line.type === 4)
        .map((line: PatrolDiffLine) => line.text).join('\n')
    } catch (error) {
      if (error instanceof MediaWikiError && error.status === 403) card.state = 'protected'
      else throw error instanceof Error ? error : new Error(String(error))
    }
  }

  async shiftPatrol(card: Suggestion, older: boolean): Promise<void> {
    const start = older ? card.previousRevisionId : card.revisionId
    if (!start || (!older && start >= card.latestRevisionId)) return
    card.state = 'loading'
    try {
      await this.loadPatrolCard(card, new WikiSite(this.languageCode()), start, older ? 'older' : 'newer')
      if (card.state === 'loading') card.state = 'ready'
    } catch { card.state = 'error' }
  }

  retryCard(card: Suggestion): void {
    const position = this.items.indexOf(card)
    if (position < 0) return
    this.items = this.items.map((item: Suggestion, index: number) =>
      index === position ? this.loadingCard() : item)
    this.fetchCard(position, this.generation).catch(() => {})
  }

  private async patrolToken(api: MediaWikiService, kind: string): Promise<string> {
    const response = JSON.parse((await api.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'tokens'], ['type', kind]
    ]), new Map<string, string>([['Cache-Control', 'no-cache']]))).body) as PatrolTokenEnvelope
    const token = kind === 'rollback' ? response.query?.tokens?.rollbacktoken :
      kind === 'watch' ? response.query?.tokens?.watchtoken : response.query?.tokens?.csrftoken
    if (!token || token.endsWith('+\\')) throw new Error('No valid patrol token')
    return token
  }

  private async patrolMessage(api: MediaWikiService, name: string, argumentsValue: string = ''): Promise<string> {
    try {
      const params = new Map<string, string>([['action', 'query'], ['meta', 'allmessages'],
        ['amenableparser', '1'], ['ammessages', name]])
      if (argumentsValue) params.set('amargs', argumentsValue)
      const response = JSON.parse((await api.query(params)).body) as PatrolMessagesEnvelope
      return response.query?.allmessages?.find((value: PatrolMessage) => value.name === name)?.content ?? ''
    } catch { return '' }
  }

  async undoPatrol(card: Suggestion, reason: string): Promise<void> {
    const api = new MediaWikiService(new WikiSite(this.languageCode()))
    const token = await this.patrolToken(api, 'csrf')
    const hint = await this.patrolMessage(api, 'undo-summary', `${card.revisionId}|${card.author}`)
    await api.postForm(new Map<string, string>([['action', 'edit']]), new Map<string, string>([
      ['title', card.title], ['summary', `${hint} ${reason}`.trim()], ['token', token],
      ['undo', `${card.revisionId}`], ['matags', 'app-suggestededit,app-undo']
    ]))
  }

  async rollbackPatrol(card: Suggestion): Promise<void> {
    const api = new MediaWikiService(new WikiSite(this.languageCode()))
    const token = await this.patrolToken(api, 'rollback')
    const hint = await this.patrolMessage(api, 'revertpage')
    const fields = new Map<string, string>([['title', card.title], ['user', card.author], ['token', token],
      ['matags', 'app-suggestededit,app-rollback']])
    if (hint) fields.set('summary', hint)
    await api.postForm(new Map<string, string>([['action', 'rollback']]), fields)
  }

  async watchPatrol(card: Suggestion, expiry: string, unwatch: boolean = false): Promise<string> {
    const api = new MediaWikiService(new WikiSite(this.languageCode()))
    const token = await this.patrolToken(api, 'watch')
    const fields = new Map<string, string>([['titles', card.title], ['expiry', expiry], ['token', token]])
    if (unwatch) fields.set('unwatch', '1')
    const result = JSON.parse((await api.postForm(new Map<string, string>([
      ['action', 'watch'], ['converttitles', ''], ['redirects', '']
    ]), fields)).body) as WatchEnvelope
    if (!result.watch?.length) throw new Error('No watch result')
    card.watched = result.watch[0].watched ?? !unwatch
    return card.watched ? 'Added to watchlist' : 'Removed from watchlist'
  }

  select(i: number): void {
    this.index = i
    if (i >= 5) {
      this.items = this.items.map((item: Suggestion, index: number) =>
        index === i - 5 ? this.loadingCard() : item)
    }
    if (this.items[i]?.state === 'loading' && !this.items[i].title) {
      this.fetchCard(i, this.generation).catch(() => {})
    }
    if (i + 2 >= this.items.length) {
      const next = this.items.length
      this.items = [...this.items, this.loadingCard()]
      this.fetchCard(next, this.generation)
    }
    if (!this.items[i].startedAt) this.items[i].startedAt = Date.now()
    this.started = this.items[i].startedAt
    this.search = ''
  }

  language(source: boolean, value: number): void {
    if (source) {
      if (this.to === value) this.to = this.from
      this.from = value
    } else {
      if (this.from === value) this.from = this.to
      this.to = value
    }
    this.reset()
  }

  tags(): boolean { return this.action === 'ADD_IMAGE_TAGS' }
  recs(): boolean { return this.action === 'IMAGE_RECOMMENDATIONS' }
  patrol(): boolean { return this.action === 'VANDALISM_PATROL' }
  translates(): boolean { return this.action.startsWith('TRANSLATE_') }
  caption(): boolean { return this.action.endsWith('_CAPTION') }

  title(): ResourceStr {
    if (!this.action) return ''
    if (this.tags()) return $r('app.string.suggested_edits_tag_images')
    if (this.recs()) return ''
    if (this.patrol()) return $r('app.string.suggested_edits_edit_patrol')
    return this.caption() ? $r('app.string.suggested_edits_caption_images') : $r('app.string.suggested_edits_describe_articles')
  }

  button(edit: boolean): Resource {
    if (this.tags()) return $r('app.string.description_edit_save')
    if (this.translates()) return edit ? $r('app.string.suggested_edits_edit_translation_button') : $r('app.string.suggested_edits_add_translation_button')
    if (this.caption()) return edit ? $r('app.string.suggested_edits_edit_caption_button') : $r('app.string.suggested_edits_add_caption_button')
    return edit ? $r('app.string.suggested_edits_edit_description_button') : $r('app.string.suggested_edits_add_description_button')
  }

  saved(): Resource {
    if (this.translates()) {
      return this.caption() ? $r('app.string.description_edit_success_saved_image_caption_in_lang_snackbar', this.languages[this.to]) :
        $r('app.string.description_edit_success_saved_in_lang_snackbar', this.languages[this.to])
    }
    return this.caption() ? $r('app.string.description_edit_success_saved_image_caption_snackbar') : $r('app.string.description_edit_success_saved_snackbar')
  }

  showZoomHint(): boolean {
    const show = this.prefs?.getSync('imageZoomTooltipShown', true) as boolean ?? true
    this.prefs?.putSync('imageZoomTooltipShown', false)
    this.prefs?.flush()
    return show
  }

  showPatrolIntro(): boolean {
    if (!this.patrol() || !(this.prefs?.getSync('showSequentialRecentEditsDiffTooltip', true) as boolean ?? true) ||
      this.items[0].state !== 'ready') return false
    this.prefs?.putSync('showSequentialRecentEditsDiffTooltip', false)
    this.prefs?.flush()
    return true
  }

  completeRecIntro(): void {
    this.prefs?.putSync('seImageRecsOnboardingShown', true)
    this.prefs?.flush()
  }

  shouldShowRecIntro(): boolean {
    return this.recs() && !(this.prefs?.getSync('seImageRecsOnboardingShown', false) as boolean ?? false)
  }

  feedback(): boolean {
    const show = survey
    survey = false
    return show
  }

  matches(): string[] {
    return this.search.length ? this.labels : []
  }

  searchTags(value: string): void {
    this.search = value
    this.labels = []
    const generation = ++this.searchGeneration
    if (!value) return
    setTimeout(() => { this.fetchTags(value, generation) }, 500)
  }

  async selectTag(card: Suggestion, label: string): Promise<void> {
    if (card.chosen.includes(label)) {
      card.toggle(label)
      return
    }
    if (!this.tagIds.has(label)) {
      const language = this.languageCode()
      const response = JSON.parse((await new MediaWikiService(WikiSite.fromUrl('https://www.wikidata.org:443'))
        .query(new Map<string, string>([['action', 'wbsearchentities'], ['type', 'item'], ['limit', '20'],
          ['search', label], ['language', language], ['uselang', language]]))).body) as EntitySearchResponse
      const match = response.search?.find((entry: EntitySearchItem) => entry.label === label)
      if (!match) return
      this.tagIds.set(label, match.id)
    }
    card.toggle(label)
  }

  private async fetchTags(value: string, generation: number): Promise<void> {
    try {
      const language = this.languageCode()
      const response = JSON.parse((await new MediaWikiService(WikiSite.fromUrl('https://www.wikidata.org:443'))
        .query(new Map<string, string>([['action', 'wbsearchentities'], ['type', 'item'], ['limit', '20'],
          ['search', value], ['language', language], ['uselang', language]]))).body) as EntitySearchResponse
      if (generation !== this.searchGeneration || this.disposed) return
      const entries = response.search ?? []
      entries.forEach((entry: EntitySearchItem) => this.tagIds.set(entry.label, entry.id))
      this.labels = entries.map((entry: EntitySearchItem) => entry.label)
    } catch {}
  }

  reason(i: number): void {
    this.reasons = this.reasons.includes(i) ? this.reasons.filter((n: number) => n !== i) : [...this.reasons, i]
  }

  async submitRecommendation(card: Suggestion, accepted: boolean, reasons: string[], revisionId: number = 0): Promise<void> {
    const site = new WikiSite(this.languageCode())
    const api = new MediaWikiService(site)
    let token = ''
    for (let attempt = 0; attempt < 3 && !token; attempt++) {
      try {
        const result = JSON.parse((await api.query(new Map<string, string>([
          ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
        ]), new Map<string, string>([['Cache-Control', 'no-cache']]))).body) as TokenEnvelope
        token = result.query?.tokens?.csrftoken ?? ''
        if (token.endsWith('+\\')) token = ''
      } catch {}
    }
    if (!token) throw new Error('No edit token')
    const body = JSON.stringify({ token: token, editRevId: revisionId, filename: card.filename,
      accepted: accepted, reasons: reasons, caption: card.filename, sectionTitle: null, sectionNumber: null })
    try {
      await api.putJson(site.coreRestUrl(`growthexperiments/v0/suggestions/addimage/feedback/${encodeURIComponent(card.title)}`), body)
    } catch {
      try {
        await api.postForm(new Map<string, string>([['action', 'growthinvalidateimagerecommendation']]),
          new Map<string, string>([['tasktype', 'image-recommendation'], ['title', card.title],
            ['filename', card.filename], ['token', token]]))
      } catch (error) {
        card.state = 'error'
        throw error instanceof Error ? error : new Error(String(error))
      }
    }
  }

  async publish(card: Suggestion, next: () => void): Promise<void> {
    if (this.publishing || card.published || !card.chosen.length) return
    this.publishing = 1
    try {
      if (!card.pageId) throw new Error('Missing Commons file id')
      const commons = new MediaWikiService(WikiSite.fromUrl('https://commons.wikimedia.org:443'))
      let token = ''
      for (let attempt = 0; attempt < 3 && !token; attempt++) {
        try {
          const response = JSON.parse((await commons.query(new Map<string, string>([
            ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
          ]), new Map<string, string>([['Cache-Control', 'no-cache']]))).body) as TokenEnvelope
          token = response.query?.tokens?.csrftoken ?? ''
          if (token.endsWith('+\\')) token = ''
        } catch {}
      }
      if (!token) throw new Error('Missing Commons edit token')
      const mediaId = `M${card.pageId}`
      const claims = card.chosen.map((label: string): TagClaim => ({
        mainsnak: { snaktype: 'value', property: 'P180', datatype: 'wikibase-item',
          datavalue: { value: { 'entity-type': 'item', id: this.tagIds.get(label) ?? '' }, type: 'wikibase-entityid' } },
        type: 'statement', id: `${mediaId}$${this.uuid()}`, rank: 'normal'
      }))
      if (claims.some((claim) => !claim.mainsnak.datavalue.value.id)) throw new Error('Missing Wikidata entity id')
      const summary = `/* add-depicts: ${card.chosen.map((label: string) =>
        `${this.tagIds.get(label)}|${label.replace(/[,|]/g, '')}`).join(',')} */`
      await commons.postForm(new Map<string, string>([['action', 'wbeditentity'], ['errorlang', 'uselang']]),
        new Map<string, string>([['id', mediaId], ['token', token], ['data', JSON.stringify({ claims: claims } as TagClaims)],
          ['summary', summary], ['matags', 'app-image-tag-add']]))
      if (this.disposed) return
      card.tags = card.chosen.slice()
      card.published = true
      this.publishing = 2
      this.publishTimer = setTimeout(() => {
        if (this.disposed) return
        this.publishing = 0
        next()
      }, 1500)
    } catch (error) {
      // Android keeps publishing set after a failed submission; the card remains visible.
      throw error instanceof Error ? error : new Error(String(error))
    }
  }

  private uuid(): string {
    return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (char: string) => {
      const n = Math.floor(Math.random() * 16)
      return (char === 'x' ? n : (n & 3) | 8).toString(16)
    })
  }
}
