import { MediaWikiService, MediaWikiError } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'

interface SlotsFieldsMainFields { content?: string }
interface SlotsFields { main?: SlotsFieldsMainFields }
interface ActionsFields { edit?: SectionActionError[] }
interface QueryFieldsTokensFields { csrftoken?: string }
interface QueryFields { pages?: SectionPage[]; tokens?: QueryFieldsTokensFields }
interface ParseFields { text?: string }
interface EditFieldsCaptchaFields { id?: string }
interface EditFields { result?: string; newrevid?: number; code?: string; info?: string;
  spamblacklist?: string; captcha?: EditFieldsCaptchaFields }


interface SectionRevision { revid?: number; slots?: SlotsFields }
interface SectionActionError { code?: string; info?: string }
interface SectionPage { title?: string; revisions?: SectionRevision[]; actions?: ActionsFields }
interface SectionQuery { query?: QueryFields }
interface ParseResult { parse?: ParseFields }
interface SaveResult { edit?: EditFields }

export interface LoadedSection { title: string; text: string; revision: number; allowed: boolean; error: string }
export interface PostedSection { revision: number; captchaId: string }

export class EditSectionService {
  private wiki: MediaWikiService
  constructor(site: string) {
    const target = site.includes('://') ? WikiSite.fromUrl(site) :
      site.includes('.') ? new WikiSite(site.split('.')[0], site) : new WikiSite(site || 'en')
    this.wiki = new MediaWikiService(target)
  }

  async load(title: string, section: number): Promise<LoadedSection> {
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
    if (section >= 0) params.set('rvsection', section.toString())
    const body = JSON.parse((await this.wiki.query(params)).body) as SectionQuery
    const page = body.query?.pages?.[0]
    return { title: page?.title ?? title, text: page?.revisions?.[0]?.slots?.main?.content ?? '',
      revision: page?.revisions?.[0]?.revid ?? 0, allowed: !page?.actions?.edit?.length,
      error: page?.actions?.edit?.[0]?.info ?? page?.actions?.edit?.[0]?.code ?? '' }
  }

  async preview(text: string): Promise<string> {
    const params = new Map<string, string>()
    params.set('action', 'parse')
    params.set('prop', 'text')
    params.set('mobileformat', '1')
    params.set('contentmodel', 'wikitext')
    params.set('disablelimitreport', '1')
    params.set('text', text)
    const body = JSON.parse((await this.wiki.post(params)).body) as ParseResult
    return body.parse?.text ?? ''
  }

  async save(title: string, section: number, revision: number, text: string, summary: string,
    minor: boolean, watch: boolean, captchaId: string, captchaWord: string): Promise<PostedSection> {
    const tokenParams = new Map<string, string>()
    tokenParams.set('action', 'query')
    tokenParams.set('meta', 'tokens')
    tokenParams.set('type', 'csrf')
    const headers = new Map<string, string>()
    headers.set('Cache-Control', 'no-cache')
    const tokenBody = JSON.parse((await this.wiki.query(tokenParams, headers)).body) as SectionQuery
    const token = tokenBody.query?.tokens?.csrftoken
    if (!token) throw new MediaWikiError('Invalid token, or login failure.')
    const params = new Map<string, string>()
    params.set('action', 'edit')
    params.set('title', title)
    if (section >= 0) params.set('section', section.toString())
    params.set('summary', summary)
    params.set('text', text)
    params.set('baserevid', revision.toString())
    params.set('token', token)
    if (minor) params.set('minor', '1')
    if (watch) params.set('watchlist', 'watch')
    if (captchaId) { params.set('captchaid', captchaId); params.set('captchaword', captchaWord) }
    const body = JSON.parse((await this.wiki.post(params)).body) as SaveResult
    if (body.edit?.result === 'Success') return { revision: body.edit.newrevid ?? 0, captchaId: '' }
    if (body.edit?.captcha) return { revision: 0, captchaId: body.edit.captcha.id ?? '' }
    throw new MediaWikiError(body.edit?.spamblacklist ?? body.edit?.code ?? body.edit?.info ??
      'Received unrecognized edit response')
  }
}
