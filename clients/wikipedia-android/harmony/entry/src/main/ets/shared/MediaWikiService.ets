import { http } from '@kit.NetworkKit'
import { WikiSite } from './WikiSite'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { i18n } from '@kit.LocalizationKit'
import { SecureCookieStore } from './SecureCookieStore'

export interface WikiHttpResult {
  status: number
  body: string
}

export class MediaWikiError extends Error {
  readonly status: number
  constructor(message: string, status: number = 0) {
    super(message)
    this.status = status
  }
}

// Each caller can supply its current language and installation/session headers.
// Runtime values are never captured as constants in this shared layer.
export class MediaWikiService {
  private static prefs?: preferences.Preferences
  static bindContext(context: common.UIAbilityContext): void {
    MediaWikiService.prefs = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    SecureCookieStore.open(context).catch(() => {})
  }

  static sessionUserName(): string {
    return SecureCookieStore.userName()
  }

  readonly site: WikiSite
  constructor(site: WikiSite) { this.site = site }

  private async headersFor(url: string, supplied: Map<string, string>): Promise<Record<string, string>> {
    await SecureCookieStore.ready()
    let installed = MediaWikiService.prefs?.getSync('readingAppInstallID', '') as string ?? ''
    if (!installed && MediaWikiService.prefs) {
      installed = 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (char: string) => {
        const n = Math.floor(Math.random() * 16)
        return (char === 'x' ? n : (n & 3) | 8).toString(16)
      })
      MediaWikiService.prefs.putSync('readingAppInstallID', installed)
      MediaWikiService.prefs.flush()
    }
    const headers: Record<string, string> = { 'Accept': 'application/json',
      'User-Agent': 'Wikipedia-HarmonyOS', 'X-WMF-UUID': installed,
      'Accept-Language': this.site.languageCode || i18n.System.getSystemLanguage() }
    const host = url.match(/^https?:\/\/([^/:?#]+)/)?.[1] ?? ''
    if (host) {
      const cookies = SecureCookieStore.cookieHeader(host)
      if (cookies) headers['Cookie'] = cookies
    }
    supplied.forEach((value: string, key: string) => { headers[key] = value })
    return headers
  }

  async query(params: Map<string, string>, headers: Map<string, string> = new Map<string, string>()): Promise<WikiHttpResult> {
    const fields: string[] = [
      'format=json', 'formatversion=2', 'errorformat=html', 'errorsuselocal=1'
    ]
    params.forEach((value: string, key: string) => {
      fields.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`)
    })
    return this.get(`${this.site.apiUrl()}?${fields.join('&')}`, headers)
  }

  async get(url: string, headers: Map<string, string> = new Map<string, string>()): Promise<WikiHttpResult> {
    const request = http.createHttp()
    const requestHeaders = await this.headersFor(url, headers)
    try {
      const response = await request.request(url, {
        method: http.RequestMethod.GET,
        header: requestHeaders,
        readTimeout: 20000,
        connectTimeout: 20000
      })
      const body: string = typeof response.result === 'string' ? response.result : ''
      if (response.responseCode >= 400) throw new MediaWikiError(body, response.responseCode)
      // MediaWiki may report a business error with an HTTP 200 response.
      if (body.indexOf('"error"') >= 0 || body.indexOf('"errors"') >= 0) {
        const parsed: WikiErrorEnvelope = JSON.parse(body) as WikiErrorEnvelope
        if (parsed.error) throw new MediaWikiError(`${parsed.error.code}: ${parsed.error.info}`)
        if (parsed.errors?.length) {
          const errors = parsed.errors
          const selected = errors.find((item: WikiErrorPayload) => (item.code ?? '').includes('blocked') ||
            (item.code ?? '').startsWith('abusefilter-')) ??
            errors.find((item: WikiErrorPayload) => (item.code ?? '').includes('assertuserfailed') ||
              (item.code ?? '').includes('notloggedin')) ?? errors[0]
          throw new MediaWikiError(selected.html || selected.info || selected.code || 'MediaWiki error')
        }
      }
      return { status: response.responseCode, body: body }
    } finally {
      request.destroy()
    }
  }

  async postForm(params: Map<string, string>, fields: Map<string, string>,
    headers: Map<string, string> = new Map<string, string>()): Promise<WikiHttpResult> {
    const query: string[] = ['format=json', 'formatversion=2', 'errorformat=html', 'errorsuselocal=1']
    params.forEach((value: string, key: string) => query.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`))
    const form: string[] = []
    fields.forEach((value: string, key: string) => form.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`))
    const requestHeaders = await this.headersFor(this.site.apiUrl(), headers)
    requestHeaders['Content-Type'] = 'application/x-www-form-urlencoded'
    const request = http.createHttp()
    try {
      const response = await request.request(`${this.site.apiUrl()}?${query.join('&')}`, {
        method: http.RequestMethod.POST, header: requestHeaders, extraData: form.join('&'),
        readTimeout: 20000, connectTimeout: 20000, usingCache: false
      })
      const body: string = typeof response.result === 'string' ? response.result : ''
      if (response.responseCode >= 400) throw new MediaWikiError(body, response.responseCode)
      const parsed = JSON.parse(body) as WikiErrorEnvelope
      if (parsed.error) throw new MediaWikiError(`${parsed.error.code}: ${parsed.error.info}`)
      if (parsed.errors?.length) throw new MediaWikiError(`${parsed.errors[0].code}: ${parsed.errors[0].info}`)
      return { status: response.responseCode, body: body }
    } finally {
      request.destroy()
    }
  }

  async post(params: Map<string, string>, headers: Map<string, string> = new Map<string, string>()): Promise<WikiHttpResult> {
    const fields: string[] = ['format=json', 'formatversion=2', 'errorformat=html', 'errorsuselocal=1']
    params.forEach((value: string, key: string) => fields.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`))
    const requestHeaders = await this.headersFor(this.site.apiUrl(), headers)
    requestHeaders['Content-Type'] = 'application/x-www-form-urlencoded'
    const request = http.createHttp()
    try {
      const response = await request.request(this.site.apiUrl(), {
        method: http.RequestMethod.POST, header: requestHeaders, extraData: fields.join('&'),
        readTimeout: 20000, connectTimeout: 20000, usingCache: false
      })
      const body: string = typeof response.result === 'string' ? response.result : ''
      if (response.responseCode >= 400) throw new MediaWikiError(body, response.responseCode)
      return { status: response.responseCode, body: body }
    } finally { request.destroy() }
  }

  async putJson(url: string, body: string, headers: Map<string, string> = new Map<string, string>()): Promise<WikiHttpResult> {
    const requestHeaders = await this.headersFor(url, headers)
    requestHeaders['Content-Type'] = 'application/json'
    const request = http.createHttp()
    try {
      const response = await request.request(url, { method: http.RequestMethod.PUT, header: requestHeaders,
        extraData: body, readTimeout: 20000, connectTimeout: 20000, usingCache: false })
      const text: string = typeof response.result === 'string' ? response.result : ''
      if (response.responseCode >= 400) throw new MediaWikiError(text, response.responseCode)
      return { status: response.responseCode, body: text }
    } finally { request.destroy() }
  }
}

interface WikiErrorPayload {
  code?: string
  info?: string
  html?: string
}

interface WikiErrorEnvelope {
  error?: WikiErrorPayload
  errors?: WikiErrorPayload[]
}
