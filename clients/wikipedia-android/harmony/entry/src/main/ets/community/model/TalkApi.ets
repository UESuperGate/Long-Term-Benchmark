import { http } from '@kit.NetworkKit'
import { WikiSite } from '../../shared/WikiSite'

interface ThumbnailFields { source?: string }
interface AutocreatetempuserFields { enabled?: boolean }
interface DataFields { name: string }
interface TokensFields { csrftoken?: string; watchtoken?: string }
interface DataFields2ThumbnailFields { source?: string }
interface DataFields2 { title: string; description?: string; thumbnail?: DataFields2ThumbnailFields }
interface DiscussiontoolseditFields { result?: string; newrevid?: number }
interface DiscussiontoolsgetthreadsFields { threads?: TalkThread[]; pageid?: number }
interface DiscussiontoolspageinfoFields { threaditemshtml?: TalkThread[] }
interface DiscussiontoolssubscribeFields { result?: string }
interface EditFields { result?: string; newrevid?: number }
interface DataFields3 { watched?: boolean }
interface ContinueFields { gpsoffset?: number }
interface HeadingFields { html?: string; level?: number }
interface DataFields4ErrorFields { code?: string; info?: string }
interface DataFields4DataFields { code?: string; html?: string }
interface DataFields4 { error?: DataFields4ErrorFields; errors?: DataFields4DataFields[] }
interface UserFields { name: string }


export interface TalkPageInfo {
  pageid?: number
  missing?: boolean
  title?: string
  description?: string
  varianttitles?: Record<string, string>
  thumbnail?: ThumbnailFields
}

export interface TalkUserInfo {
  name?: string
  editcount?: number
  anon?: boolean
}

export interface TalkQuery {
  pages?: TalkPageInfo[]
  userinfo?: TalkUserInfo
  autocreatetempuser?: AutocreatetempuserFields
  allusers?: DataFields[]
  tokens?: TokensFields
  prefixsearch?: DataFields2[]
}

export interface TalkResponse {
  query?: TalkQuery
  discussiontoolsedit?: DiscussiontoolseditFields
  discussiontoolsgetthreads?: DiscussiontoolsgetthreadsFields
  discussiontoolspageinfo?: DiscussiontoolspageinfoFields
  subscriptions?: Record<string, number>
  discussiontoolssubscribe?: DiscussiontoolssubscribeFields
  edit?: EditFields
  watch?: DataFields3[]
  continue?: ContinueFields
}

export interface TalkThread {
  id?: string
  name?: string
  html?: string
  author?: string
  timestamp?: string
  level?: number
  replies?: TalkThread[]
  heading?: HeadingFields
}

export class TalkApi {
  private site: WikiSite

  constructor(language: string = 'en', authority: string = '') {
    this.site = new WikiSite(language, authority)
  }

  private async send(url: string, method: http.RequestMethod, body?: string, contentType: string = ''): Promise<string> {
    const request = http.createHttp()
    const headers: Record<string, string> = { 'Accept': 'application/json', 'Accept-Language': this.site.languageCode }
    if (contentType) headers['Content-Type'] = contentType
    try {
      const response = await request.request(url, {
        method: method, header: headers, extraData: body || undefined, connectTimeout: 20000, readTimeout: 20000
      })
      const result = typeof response.result === 'string' ? response.result : ''
      if (response.responseCode >= 400) throw new Error(`HTTP ${response.responseCode}: ${result}`)
      if (result.includes('"errors"') || result.includes('"error"')) {
        const error = JSON.parse(result) as DataFields4
        if (error.errors && error.errors.length) throw new Error(error.errors[0].html || error.errors[0].code || 'MediaWiki error')
        if (error.error) throw new Error(error.error.info || error.error.code || 'MediaWiki error')
      }
      return result
    } finally { request.destroy() }
  }

  private url(params: Map<string, string>): string {
    const fields: string[] = ['format=json', 'formatversion=2', 'errorformat=html', 'errorsuselocal=1']
    params.forEach((value: string, key: string) => fields.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`))
    return `${this.site.apiUrl()}?${fields.join('&')}`
  }

  async query(params: Map<string, string>): Promise<TalkResponse> {
    return JSON.parse(await this.send(this.url(params), http.RequestMethod.GET)) as TalkResponse
  }

  async pageInfo(title: string): Promise<TalkResponse> {
    return this.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'siteinfo|userinfo'], ['uiprop', 'editcount'],
      ['siprop', 'general|autocreatetempuser'], ['titles', title]
    ]))
  }

  async users(prefix: string): Promise<string[]> {
    const response = await this.query(new Map<string, string>([
      ['action', 'query'], ['list', 'allusers'], ['auwitheditsonly', '1'], ['auprefix', prefix], ['aulimit', '10']
    ]))
    return (response.query?.allusers || []).map((user: UserFields) => user.name)
  }

  async preview(title: string, wikitext: string): Promise<string> {
    return this.send(this.site.restUrl(`transform/wikitext/to/mobile-html/${encodeURIComponent(title.replace(/ /g, '_'))}`),
      http.RequestMethod.POST, JSON.stringify({ wikitext: wikitext }), 'application/json')
  }

  async publish(page: string, commentId: string, subject: string, wikitext: string): Promise<number> {
    const tokenResponse = await this.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
    ]))
    const token = tokenResponse.query?.tokens?.csrftoken
    if (!token) throw new Error('Missing CSRF token')
    const params = new Map<string, string>([
      ['page', page], ['wikitext', wikitext], ['token', token],
      ['matags', commentId ? 'app-talk-reply' : 'app-talk-topic']
    ])
    params.set(commentId ? 'commentid' : 'sectiontitle', commentId || subject)
    const fields: string[] = []
    params.forEach((value: string, key: string) => fields.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`))
    const response = JSON.parse(await this.send(this.url(new Map<string, string>([
      ['action', 'discussiontoolsedit'], ['paction', commentId ? 'addcomment' : 'addtopic']
    ])), http.RequestMethod.POST, fields.join('&'), 'application/x-www-form-urlencoded')) as TalkResponse
    if (!response.discussiontoolsedit) throw new Error('Missing edit result')
    return response.discussiontoolsedit.newrevid || 0
  }

  async threads(page: string): Promise<TalkThread[]> {
    const response = await this.query(new Map<string, string>([
      ['action', 'discussiontoolsgetthreads'], ['page', page]
    ]))
    return response.discussiontoolsgetthreads?.threads || []
  }

  async pageThreads(page: string): Promise<TalkThread[]> {
    const response = await this.query(new Map<string, string>([
      ['action', 'discussiontoolspageinfo'], ['prop', 'threaditemshtml'], ['page', page]
    ]))
    return response.discussiontoolspageinfo?.threaditemshtml || []
  }

  async subscribed(name: string): Promise<boolean> {
    const response = await this.query(new Map<string, string>([
      ['action', 'discussiontoolsgetsubscriptions'], ['commentname', name]
    ]))
    return (response.subscriptions?.[name] || 0) > 0
  }

  async setSubscription(page: string, name: string, subscribe: boolean): Promise<boolean> {
    const tokenResponse = await this.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
    ]))
    const token = tokenResponse.query?.tokens?.csrftoken
    if (!token) throw new Error('Missing CSRF token')
    const fields = `page=${encodeURIComponent(page)}&commentname=${encodeURIComponent(name)}&token=${encodeURIComponent(token)}` +
      (subscribe ? '&subscribe=true' : '')
    const response = JSON.parse(await this.send(this.url(new Map<string, string>([
      ['action', 'discussiontoolssubscribe']
    ])), http.RequestMethod.POST, fields, 'application/x-www-form-urlencoded')) as TalkResponse
    if (!response.discussiontoolssubscribe) throw new Error('Missing subscription result')
    return subscribe
  }

  async undo(page: string, revision: number): Promise<number> {
    const tokenResponse = await this.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'tokens'], ['type', 'csrf']
    ]))
    const token = tokenResponse.query?.tokens?.csrftoken
    if (!token) throw new Error('Missing CSRF token')
    const fields = `title=${encodeURIComponent(page)}&token=${encodeURIComponent(token)}&undo=${revision}`
    const response = JSON.parse(await this.send(this.url(new Map<string, string>([
      ['action', 'edit']
    ])), http.RequestMethod.POST, fields, 'application/x-www-form-urlencoded')) as TalkResponse
    if (response.edit?.result !== 'Success') throw new Error('Undo failed')
    return response.edit.newrevid || 0
  }

  async watch(page: string, currentlyWatched: boolean, expiry: string = 'never'): Promise<boolean> {
    const tokenResponse = await this.query(new Map<string, string>([
      ['action', 'query'], ['meta', 'tokens'], ['type', 'watch']
    ]))
    const token = tokenResponse.query?.tokens?.watchtoken
    if (!token) throw new Error('Missing watch token')
    const fields = `titles=${encodeURIComponent(page)}&expiry=${encodeURIComponent(expiry)}&token=${encodeURIComponent(token)}` +
      (currentlyWatched ? '&unwatch=1' : '')
    const response = JSON.parse(await this.send(this.url(new Map<string, string>([
      ['action', 'watch'], ['converttitles', ''], ['redirects', '']
    ])), http.RequestMethod.POST, fields, 'application/x-www-form-urlencoded')) as TalkResponse
    if (!response.watch || !response.watch.length) throw new Error('Missing watch result')
    return response.watch[0].watched === true
  }

  async archives(prefix: string, offset: number, limit: number): Promise<TalkResponse> {
    const params = new Map<string, string>([
      ['action', 'query'], ['redirects', ''], ['converttitles', ''],
      ['prop', 'description|pageimages|coordinates|info'], ['piprop', 'thumbnail'], ['pilicense', 'any'],
      ['generator', 'prefixsearch'], ['gpsnamespace', '0'], ['inprop', 'varianttitles|displaytitle'],
      ['pithumbsize', '330'], ['gpssearch', `${prefix}/`], ['gpslimit', String(limit)]
    ])
    if (offset > 0) params.set('gpsoffset', String(offset))
    return this.query(params)
  }
}
