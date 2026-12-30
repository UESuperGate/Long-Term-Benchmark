import { MediaWikiService, MediaWikiError } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'
import { EditSummary } from '../model/DescriptionEditPage/DescriptionParams'
import { http } from '@kit.NetworkKit'

interface SlotsFieldsMainFields { content?: string }
interface SlotsFields { main?: SlotsFieldsMainFields }
interface ActionsFields { edit?: WikiActionError[] }
interface QueryFieldsTokensFields { csrftoken?: string }
interface QueryFields { pages?: WikiPage[]; tokens?: QueryFieldsTokensFields }
interface EditFieldsCaptchaFields { id?: string }
interface EditFields { result?: string; newrevid?: number; code?: string; info?: string;
  spamblacklist?: string; captcha?: EditFieldsCaptchaFields }
interface DataFields { code?: string; info?: string }
interface ThumbnailFields { source?: string }
interface TitlesFields { display?: string }
interface FancycaptchareloadFields { index?: string }
interface DataFields2 { content: string; revision: number }


interface WikiRevision { revid?: number; slots?: SlotsFields }
interface WikiActionError { code?: string; info?: string }
interface WikiPage { actions?: ActionsFields; revisions?: WikiRevision[] }
interface WikiQuery { query?: QueryFields }
interface WikiEdit { edit?: EditFields; success?: number; errors?: DataFields[] }
interface WikiSummary { description?: string; extract_html?: string; thumbnail?: ThumbnailFields;
  titles?: TitlesFields; revision?: number }
interface SuggestionResponse { prediction?: string[]; blp?: boolean }
interface CaptchaReload { fancycaptchareload?: FancycaptchareloadFields }

export interface EditPostResult { revision: number; captchaId?: string }

export class DescriptionEditService {
  private readonly site: WikiSite
  private readonly wiki: MediaWikiService

  constructor(language: string) {
    this.site = new WikiSite(language)
    this.wiki = new MediaWikiService(this.site)
  }

  async summary(title: string): Promise<EditSummary> {
    const headers = new Map<string, string>()
    headers.set('x-analytics', 'preview=1')
    headers.set('Accept', 'application/json; charset=utf-8; profile="https://www.mediawiki.org/wiki/Specs/Summary/1.2.0"')
    const result = await this.wiki.get(this.site.restUrl(`page/summary/${encodeURIComponent(title.replace(/ /g, '_'))}`), headers)
    const body = JSON.parse(result.body) as WikiSummary
    return { title: title, displayTitle: body.titles?.display ?? title,
      description: body.description, extractHtml: body.extract_html, thumbnailUrl: body.thumbnail?.source }
  }

  async suggestions(language: string, title: string): Promise<SuggestionResponse> {
    const request = http.createHttp()
    try {
      const response = await request.request('https://api.wikimedia.org:443/service/lw/inference/v1/models/article-descriptions:predict', {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json', 'Accept': 'application/json' },
        extraData: JSON.stringify({ lang: language, title: title, num_beams: 2 }),
        readTimeout: 20000, connectTimeout: 20000
      })
      if (response.responseCode >= 400 || typeof response.result !== 'string') {
        throw new MediaWikiError('Suggested descriptions unavailable', response.responseCode)
      }
      return JSON.parse(response.result) as SuggestionResponse
    } finally { request.destroy() }
  }

  async refreshCaptcha(): Promise<string> {
    const params = new Map<string, string>()
    params.set('action', 'fancycaptchareload')
    const body = JSON.parse((await this.wiki.query(params)).body) as CaptchaReload
    return body.fancycaptchareload?.index ?? ''
  }

  async firstSection(title: string): Promise<DataFields2> {
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('prop', 'revisions|info')
    params.set('meta', 'siteinfo|userinfo')
    params.set('uiprop', 'editcount')
    params.set('siprop', 'general|autocreatetempuser')
    params.set('rvslots', 'main')
    params.set('rvprop', 'content|timestamp|ids')
    params.set('rvlimit', '1')
    params.set('converttitles', '')
    params.set('intestactions', 'edit')
    params.set('intestactionsdetail', 'full')
    params.set('inprop', 'editintro')
    params.set('titles', title)
    params.set('rvsection', '0')
    const data = JSON.parse((await this.wiki.query(params)).body) as WikiQuery
    const page = data.query?.pages?.[0]
    if (page?.actions?.edit?.length) {
      throw new MediaWikiError(page.actions.edit[0].info ?? page.actions.edit[0].code ?? 'Editing is not permitted', 403)
    }
    return { content: page?.revisions?.[0]?.slots?.main?.content ?? '', revision: page?.revisions?.[0]?.revid ?? 0 }
  }

  private async token(service: MediaWikiService): Promise<string> {
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('meta', 'tokens')
    params.set('type', 'csrf')
    const headers = new Map<string, string>()
    headers.set('Cache-Control', 'no-cache')
    const data = JSON.parse((await service.query(params, headers)).body) as WikiQuery
    const token = data.query?.tokens?.csrftoken ?? ''
    if (!token) throw new MediaWikiError('Invalid token, or login failure.')
    return token
  }

  async post(title: string, language: string, text: string, original: string, action: string,
    source: string, captchaId: string = '', captchaWord: string = ''): Promise<EditPostResult> {
    const local = !action.endsWith('_CAPTION') && (language === 'en' || language.startsWith('test'))
    const site = local ? this.site : new WikiSite(language, action.endsWith('_CAPTION') ?
      'commons.wikimedia.org' : 'www.wikidata.org')
    const target = local ? this.wiki : new MediaWikiService(site)
    const section = await this.firstSection(title)
    const token = await this.token(target)
    const params = new Map<string, string>()
    const tags: string[] = []
    if (source === 'SUGGESTED_EDITS') tags.push('app-suggestededit')
    if (action === 'TRANSLATE_DESCRIPTION') tags.push('app-description-translate')
    else if (action === 'TRANSLATE_CAPTION') tags.push('app-image-caption-translate')
    else if (action === 'ADD_CAPTION') tags.push('app-image-caption-add')
    else tags.push(original ? 'app-description-change' : 'app-description-add')
    params.set('matags', tags.join(','))
    params.set('token', token)
    if (local) {
      params.set('action', 'edit')
      params.set('title', title)
      params.set('section', '0')
      params.set('baserevid', section.revision.toString())
      params.set('summary', original ? 'Updated short description' : 'Added short description')
      const pattern = /(\{\{[Ss]hort description\|(?:1=)?)([^}|]+)([^}]*\}\})/
      params.set('text', pattern.test(section.content) ? section.content.replace(pattern, `$1${text}$3`) :
        `{{Short description|${text}}}\n${section.content}`)
      if (captchaId) { params.set('captchaid', captchaId); params.set('captchaword', captchaWord) }
    } else {
      params.set('action', action.endsWith('_CAPTION') ? 'wbsetlabel' : 'wbsetdescription')
      params.set('errorlang', 'uselang')
      params.set('language', language)
      params.set('uselang', language)
      params.set('site', action.endsWith('_CAPTION') ? 'commonswiki' : `${this.site.dbName()}`)
      params.set('title', title)
      params.set('value', text)
    }
    const body = JSON.parse((await target.post(params)).body) as WikiEdit
    if (local) {
      if (body.edit?.result === 'Success') return { revision: body.edit.newrevid ?? 0 }
      if (body.edit?.captcha?.id) return { revision: 0, captchaId: body.edit.captcha.id }
      throw new MediaWikiError(body.edit?.code ?? body.edit?.info ?? body.edit?.spamblacklist ?? 'Unknown edit response')
    }
    if ((body.success ?? 0) > 0) return { revision: 0 }
    throw new MediaWikiError(body.errors?.[0]?.code ?? 'Unknown entity response')
  }

  async waitForRevision(title: string, expected: number): Promise<void> {
    for (let attempt = 0; attempt < 10; attempt++) {
      await new Promise<void>((resolve: () => void) => setTimeout(resolve, 2000))
      const headers = new Map<string, string>()
      headers.set('Cache-Control', 'max-age=0')
      const result = await this.wiki.get(this.site.restUrl(`page/summary/${encodeURIComponent(title.replace(/ /g, '_'))}`), headers)
      const body = JSON.parse(result.body) as WikiSummary
      if ((body.revision ?? 0) >= expected) return
    }
  }
}
