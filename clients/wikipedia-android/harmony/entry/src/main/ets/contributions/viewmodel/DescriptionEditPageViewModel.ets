import { DescriptionParams, DescriptionResult, EditSummary, EditTitle } from '../model/DescriptionEditPage/DescriptionParams'
import { mainShell } from '../../launch/MainShell'
import { MediaWikiService, MediaWikiError } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'
import { DescriptionEditService } from './DescriptionEditService'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

interface QueryFieldsTokensFields { csrftoken?: string }
interface QueryFields { tokens?: QueryFieldsTokensFields }
interface EntityFields { lastrevid?: number }


interface DescriptionTokenResponse { query?: QueryFields }
interface DescriptionPostResponse { success?: number; entity?: EntityFields }


@ObservedV2
export class DescriptionEditPageViewModel {
  @Trace params: DescriptionParams = {}
  @Trace source: EditSummary = {}
  @Trace summary: EditSummary = {}
  @Trace previewSummary: EditSummary = {}
  @Trace previewState: 'loading' | 'content' | 'error' | 'offline' | 'missing' | 'userMissing' = 'loading'
  @Trace action: string = 'ADD_DESCRIPTION'
  @Trace lang: string = 'en'
  @Trace original: string = ''
  @Trace text: string = ''
  @Trace review: boolean = false
  @Trace signedIn: boolean = false
  @Trace loading: boolean = false
  @Trace permissionError: string = ''
  @Trace saving: boolean = false
  @Trace valid: boolean = false
  @Trace message?: Resource
  @Trace suggestions: string[] = []
  @Trace requesting: boolean = false
  @Trace tooltip: boolean = false
  @Trace captcha: boolean = false
  @Trace token: string = ''
  @Trace reasons: boolean[] = []
  @Trace other: string = ''
  private validationTimer: number = -1
  private loadTimer: number = -1
  private saveTimer: number = -1
  private tooltipTimer: number = -1
  private suggestionTimer: number = -1
  private flagged: string = ''
  private captchaId: string = ''
  private store?: preferences.Preferences

  init(p: DescriptionParams, notify: (message: ResourceStr) => void, context: common.UIAbilityContext): void {
    this.store = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    this.params = p
    this.action = p.intentAction ?? p.action ?? 'ADD_DESCRIPTION'
    this.signedIn = !!(mainShell.accountName || MediaWikiService.sessionUserName())
    const title: EditTitle = typeof p.title === 'string' ? { text: p.title } : (p.title ?? {})
    this.source = p.sourceSummary ?? { displayTitle: title.displayText ?? title.text ?? 'Wikipedia',
      pageTitle: title, lang: title.wikiSite?.languageCode, description: title.description }
    this.summary = this.translate() ? p.targetSummary ?? this.source : this.source
    this.lang = title.wikiSite?.languageCode ?? this.summary.lang ?? 'en'
    this.original = title.description ?? this.summary.pageTitle?.description ?? this.summary.description ?? ''
    this.text = p.description ?? this.original
    this.review = p.inReviewing ?? false
    this.validate()
    this.loading = (!this.source.extractHtml &&
      ['PAGE_ACTIVITY', 'PAGE_EDIT_PENCIL', 'PAGE_EDIT_HIGHLIGHT'].includes(p.invokeSource ?? 'PAGE_ACTIVITY'))
    if (this.loading) {
      void this.loadSummary(title.text ?? '', notify)
    } else {
      void this.requestSuggestions(notify)
    }
  }

  private async loadSummary(title: string, notify: (message: ResourceStr) => void): Promise<void> {
    try {
      const service = new DescriptionEditService(this.lang)
      const results = await Promise.all([service.summary(title), service.firstSection(title)])
      this.source = mergeSummary(this.source, results[0])
      if (!this.translate()) this.summary = this.source
      this.loading = false
      void this.requestSuggestions(notify)
    } catch (error) {
      console.error(`Description summary load failed: ${error}`)
      if (error instanceof MediaWikiError && error.status === 403) {
        this.permissionError = error.message
        this.loading = false
        notify(error.message)
      }
    }
  }

  private async requestSuggestions(notify: (message: ResourceStr) => void): Promise<void> {
    const supported = 'ru vi ja de ro fr fi ko es zh it nl ar tr hi cs lt lv kk et ni si gu my'.split(' ')
    if (!this.params.preBeta || !supported.includes(this.lang) || this.text.trim()) {
      return
    }
    this.requesting = true
    try {
      const title = typeof this.params.title === 'string' ? this.params.title : this.params.title?.text ?? ''
      const response = await new DescriptionEditService(this.lang).suggestions(this.lang, title)
      this.requesting = false
      if (!response.blp || (this.params.editCount ?? 0) > 50) {
        const list = response.prediction ?? []
        this.suggestions = list.filter((v: string, i: number) => list.indexOf(v) === i).slice(0, 2)
        if (this.suggestions.length && !this.prefBool('seMachineGeneratedDescriptionsTooltipShown', false)) {
          this.tooltipTimer = setTimeout(() => {
            this.tooltip = true
            this.writePref('seMachineGeneratedDescriptionsTooltipShown', true)
            this.tooltipTimer = setTimeout(() => { this.tooltip = false }, 5000)
          }, 500)
        }
      }
    } catch (failure) {
      this.requesting = false
      console.error(`Suggestions unavailable: ${failure}`)
      notify($r('app.string.error_unknown'))
    }
  }

  dispose(): void {
    clearTimeout(this.validationTimer)
    clearTimeout(this.loadTimer)
    clearTimeout(this.saveTimer)
    clearTimeout(this.tooltipTimer)
    clearTimeout(this.suggestionTimer)
  }

  tutorial(): boolean {
    if (this.action !== 'ADD_DESCRIPTION' || !this.prefBool('descriptionEditTutorialEnabled', true)) {
      return false
    }
    this.writePref('descriptionEditTutorialEnabled', false)
    return true
  }

  private prefBool(key: string, fallback: boolean): boolean {
    return this.store ? this.store.getSync(key, fallback) as boolean : fallback
  }

  private writePref(key: string, value: string | boolean | number): void {
    this.store?.putSync(key, value)
    this.store?.flush().catch((failure: Error) => console.error(`Saving edit preference: ${failure}`))
  }

  caption(): boolean {
    return this.action.endsWith('_CAPTION')
  }

  translate(): boolean {
    return this.action.startsWith('TRANSLATE_')
  }

  localWiki(): boolean {
    return !this.caption() && (this.lang === 'en' || this.lang.startsWith('test'))
  }

  dark(): boolean {
    return this.review && this.caption()
  }

  captchaImageUrl(): string {
    return `https://${this.lang}.wikipedia.org:443/w/index.php?title=Special:Captcha/image&wpCaptchaId=${encodeURIComponent(this.captchaId)}`
  }

  async refreshCaptcha(): Promise<void> {
    try {
      this.captchaId = await new DescriptionEditService(this.lang).refreshCaptcha()
      this.token = ''
    } catch (failure) {
      this.captcha = false
      console.error(`Captcha refresh failed: ${failure}`)
    }
  }

  header(): Resource {
    if (this.review) {
      return this.caption() ? $r('app.string.suggested_edits_review_image_caption') :
        $r('app.string.suggested_edits_review_description')
    }
    if (this.original) {
      return this.caption() ? $r('app.string.description_edit_edit_image_caption') :
        $r('app.string.description_edit_edit_description')
    }
    if (this.caption()) {
      return this.translate() ? $r('app.string.description_edit_translate_image_caption') :
        $r('app.string.description_edit_add_image_caption')
    }
    return this.translate() ? $r('app.string.description_edit_translate_description') :
      $r('app.string.suggested_edits_add_description_button')
  }

  excerpt(): string {
    if (this.action === 'ADD_CAPTION' && this.source.pageTitle?.description) {
      return ''
    }
    const raw = this.translate() || this.caption() ? this.source.description : this.source.extractHtml
    return (raw ?? '').replace(/<[^>]*>/g, '').replace(/&amp;/g, '&').trim()
  }

  title(): string {
    return this.summary.displayTitle ?? this.summary.title ?? this.summary.pageTitle?.displayText ?? ''
  }

  previewUri(): string {
    const preview = this.translate() ? this.summary : this.source
    const title = preview.pageTitle?.text ?? preview.title ?? ''
    return new WikiSite(preview.lang ?? this.lang).pageUrl(title)
  }

  async loadPreview(): Promise<void> {
    const preview = this.translate() ? this.summary : this.source
    const title = preview.pageTitle?.text ?? preview.title ?? ''
    this.previewSummary = preview
    this.previewState = 'loading'
    try {
      const result = await new DescriptionEditService(preview.lang ?? this.lang).summary(title)
      this.previewSummary = mergeSummary(preview, result)
      this.previewState = 'content'
    } catch (failure) {
      this.previewState = failure instanceof MediaWikiError && failure.status === 404 ? 'missing' :
        `${failure}`.includes('timeout') || `${failure}`.includes('network') ? 'offline' : 'error'
    }
  }

  allowed(): boolean {
    return this.params.editingAllowed !== false && !this.permissionError && !this.loading
  }

  ready(): boolean {
    return this.allowed() && this.valid && this.original !== this.text && !this.saving
  }

  change(value: string): void {
    this.text = value
    clearTimeout(this.validationTimer)
    this.validationTimer = setTimeout(() => this.validate(), 1000)
  }

  private article(text: string): boolean {
    const first = text.split(' ')[0]
    switch (this.lang) {
      case 'en': return ['a', 'an', 'the'].includes(first)
      case 'de': return 'der den dem des das die ein eine einer einen einem eines keine keinen keiner'.split(' ').includes(first)
      case 'es': return 'el los la las un unos una unas'.split(' ').includes(first)
      case 'fr': return first.startsWith("l'") || 'le la les un une des'.split(' ').includes(first)
      default: return false
    }
  }

  validate(): void {
    const text = this.text.trim().toLowerCase()
    this.valid = false
    this.message = undefined
    if (!text) {
      return
    }
    if (text.length < 2) {
      this.message = $r('app.string.description_too_short')
      return
    }
    if (!this.caption() && (/[!,?]$/.test(text) || (this.lang !== 'cs' && text.endsWith('.')))) {
      this.message = $r('app.string.description_ends_with_punctuation')
      return
    }
    this.valid = true
    if (this.lang === 'en' && text.length > 90) {
      this.message = $r('app.string.description_too_long')
    } else if (!this.caption() && this.article(text)) {
      this.message = $r('app.string.description_starts_with_article')
    } else if (!this.caption() && this.lang === 'en' && /^[a-z]/.test(this.text)) {
      this.message = $r('app.string.description_starts_with_lowercase')
    } else if (this.params.detectedLanguage && this.params.detectedLanguage !== this.lang &&
      this.params.detectedLanguage !== this.lang.split('-')[0]) {
      // TODO(data-layer) ML Kit language detection.
      this.message = $r('app.string.description_verification_notice')
    }
  }

  beginReport(value: string): void {
    this.flagged = value
    this.other = ''
    this.reasons = [false, false, false, false]
  }

  report(): boolean {
    // TODO(data-layer) Submit the flagged suggestion and selected reasons.
    return !!this.flagged && (this.reasons.includes(true) || !!this.other)
  }

  cancel(): boolean {
    if (this.captcha) {
      this.captcha = false
      this.token = ''
    } else if (this.review) {
      this.review = false
    } else {
      return false
    }
    return true
  }

  async publish(success: (prompt: boolean, result: DescriptionResult) => void,
    error: (message: ResourceStr) => void): Promise<void> {
    this.validate()
    if (!this.ready()) {
      return
    }
    if (!this.review) {
      this.review = true
      return
    }
    this.saving = true
    const source = this.params.invokeSource ?? 'PAGE_ACTIVITY'
    const result: DescriptionResult = { extraSourceAddedContribution: this.text.trim(),
      intentExtraInvokeSource: source, intentExtraAction: this.action }
    try {
      const title = typeof this.params.title === 'string' ? this.params.title : this.params.title?.text ?? ''
      const service = new DescriptionEditService(this.lang)
      let revision = 0
      let captchaId = ''
      if (this.localWiki()) {
        const posted = await service.post(title, this.lang, this.text.trim(), this.original, this.action,
          source, this.captchaId, this.token)
        revision = posted.revision
        captchaId = posted.captchaId ?? ''
      } else {
        await this.publishRemote()
      }
      if (captchaId) {
        this.captchaId = captchaId
        this.captcha = true
        this.saving = false
        return
      }
      if (!this.signedIn) this.writePref('lastAnonEditTime', Date.now())
      if (this.localWiki()) await service.waitForRevision(title, revision)
      else await new Promise<void>((resolve: () => void) => setTimeout(resolve, 4000))
      this.saving = false
      this.writePref('lastDescriptionEditTime', Date.now())
      if (!this.signedIn) {
        const count = this.store?.getSync('totalAnonDescriptionsEdited', 0) as number ?? 0
        this.writePref('totalAnonDescriptionsEdited', count + 1)
      }
      this.writePref('suggestedEditsReactivationPassStageOne', false)
      const prompt = this.prefBool('showDescriptionEditSuccessPrompt', true) && source !== 'SUGGESTED_EDITS'
      if (prompt) this.writePref('showDescriptionEditSuccessPrompt', false)
      success(prompt, result)
    } catch (failure) {
      this.saving = false
      error(`${failure}`)
    }
  }

  private async publishRemote(): Promise<void> {
    const site = this.caption() ? WikiSite.fromUrl('https://commons.wikimedia.org:443') :
      WikiSite.fromUrl('https://www.wikidata.org:443')
    const api = new MediaWikiService(site)
    const tokenResponse = JSON.parse((await api.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
    ]), new Map<string, string>([['Cache-Control', 'no-cache']]))).body) as DescriptionTokenResponse
    const token = tokenResponse.query?.tokens?.csrftoken
    if (!token || token.endsWith('+\\')) throw new Error('No valid edit token')
    const articleSite = new WikiSite(this.lang)
    const title = this.summary.pageTitle?.text ?? this.summary.title ?? this.summary.displayTitle ??
      (typeof this.params.title === 'string' ? this.params.title : this.params.title?.text) ?? ''
    if (!title) throw new Error('Missing edit title')
    const fields = new Map<string, string>([['language', this.lang], ['uselang', this.lang],
      ['site', this.caption() ? 'commonswiki' : articleSite.dbName()], ['title', title],
      ['value', this.text.trim()], ['token', token], ['matags', 'app-suggestededit']])
    if (mainShell.accountName || MediaWikiService.sessionUserName()) fields.set('assert', 'user')
    const response = JSON.parse((await api.postForm(new Map<string, string>([
      ['action', this.caption() ? 'wbsetlabel' : 'wbsetdescription'], ['errorlang', 'uselang']
    ]), fields)).body) as DescriptionPostResponse
    if (response.success !== 1 && !response.entity) throw new Error('Description edit was not accepted')
  }
}

function mergeSummary(base: EditSummary, update: EditSummary): EditSummary {
  return {
    title: update.title ?? base.title,
    displayTitle: update.displayTitle ?? base.displayTitle,
    pageTitle: update.pageTitle ?? base.pageTitle,
    lang: update.lang ?? base.lang,
    description: update.description ?? base.description,
    extractHtml: update.extractHtml ?? base.extractHtml,
    thumbnailUrl: update.thumbnailUrl ?? base.thumbnailUrl
  }
}
