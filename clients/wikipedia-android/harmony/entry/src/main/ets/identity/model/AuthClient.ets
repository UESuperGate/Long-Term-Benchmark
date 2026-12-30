import { http } from '@kit.NetworkKit'
import { WikiSite } from '../../shared/WikiSite'
import { preferences } from '@kit.ArkData'
import { common, bundleManager } from '@kit.AbilityKit'
import { SecureCookieStore } from '../../shared/SecureCookieStore'

interface LoginToken { logintoken?: string; createaccounttoken?: string }
interface LoginTokenQuery { tokens?: LoginToken }
interface LoginTokenReply { query?: LoginTokenQuery }
interface LoginRequest { id?: string }
interface LoginResult { status?: string; username?: string; message?: string; messagecode?: string;
  requests?: LoginRequest[] }
interface LoginReply { clientlogin?: LoginResult }
interface UserInfo { id?: number; groups?: string[] }
interface UserInfoQuery { userinfo?: UserInfo }
interface UserInfoReply { query?: UserInfoQuery }
interface CaptchaId { value?: string }
interface AuthFields { captchaId?: CaptchaId }
interface AuthMetadata { type?: string; key?: string }
interface AuthRequest { provider?: string; metadata?: AuthMetadata; fields?: AuthFields }
interface AuthManagerInfo { requests?: AuthRequest[] }
interface CreateRequirementsQuery { tokens?: LoginToken; authmanagerinfo?: AuthManagerInfo }
interface CreateRequirements { query?: CreateRequirementsQuery }
interface UserCreateError { code?: string }
interface UserRecord { name?: string; cancreate?: boolean; cancreateerror?: UserCreateError[] }
interface UserQuery { users?: UserRecord[] }
interface UserReply { query?: UserQuery }
interface CreateResult { status?: string; username?: string; message?: string; messagecode?: string }
interface CreateReply { createaccount?: CreateResult }
interface CaptchaReload { index?: string }
interface CaptchaReply { fancycaptchareload?: CaptchaReload }
interface DisclaimerMessage { name?: string; content?: string; missing?: boolean }
interface DisclaimerQuery { allmessages?: DisclaimerMessage[] }
interface DisclaimerReply { query?: DisclaimerQuery }
interface LoginChallengesQuery { authmanagerinfo?: AuthManagerInfo }
interface LoginChallenges { query?: LoginChallengesQuery }

export class AuthClient {
  private static cookie: string = ''
  private static prefs?: preferences.Preferences
  private static loginToken: string = ''
  static currentToken(): string { return AuthClient.loginToken }
  static site: WikiSite = new WikiSite('en')

  static async bindContext(context: common.UIAbilityContext): Promise<void> {
    const bundleName = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).name
    AuthClient.prefs = preferences.getPreferencesSync(context, { name: `${bundleName}_preferences` })
    await SecureCookieStore.open(context)
    AuthClient.cookie = SecureCookieStore.cookieHeader(AuthClient.site.authority)
  }

  static setAccountName(name: string): void {
    AuthClient.prefs?.putSync('account_name', name)
    AuthClient.prefs?.flushSync()
  }

  private static async request(params: Map<string, string>, post: boolean = false,
    body?: string): Promise<string> {
    await SecureCookieStore.ready()
    AuthClient.cookie = SecureCookieStore.cookieHeader(AuthClient.site.authority)
    const request = http.createHttp()
    const fields: string[] = ['format=json', 'formatversion=2', 'errorformat=html', 'errorsuselocal=1']
    params.forEach((value, key) => fields.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`))
    const headers: Record<string, string> = { 'Accept': 'application/json' }
    if (AuthClient.cookie) headers['Cookie'] = AuthClient.cookie
    if (post) headers['Content-Type'] = 'application/x-www-form-urlencoded'
    try {
      const response = await request.request(`${AuthClient.site.apiUrl()}?${fields.join('&')}`, {
        method: post ? http.RequestMethod.POST : http.RequestMethod.GET,
        header: headers, extraData: post && body ? body : undefined,
        readTimeout: 20000, connectTimeout: 20000
      })
      if (response.responseCode >= 400) throw new Error(`HTTP ${response.responseCode}`)
      const responseHeaders = response.header as Record<string, string | string[]>
      const cookiesValue = responseHeaders['set-cookie'] ?? responseHeaders['Set-Cookie']
      const cookies = typeof cookiesValue === 'string' ? cookiesValue :
        Array.isArray(cookiesValue) ? cookiesValue.join(',') : ''
      if (cookies) {
        await SecureCookieStore.update(AuthClient.site.authority, cookies)
        AuthClient.cookie = SecureCookieStore.cookieHeader(AuthClient.site.authority)
      }
      const result = typeof response.result === 'string' ? response.result : ''
      if (!result) throw new Error('Empty response')
      return result
    } finally { request.destroy() }
  }

  static async clearSession(): Promise<void> {
    AuthClient.cookie = ''
    AuthClient.loginToken = ''
    await SecureCookieStore.clear()
  }

  static async token(): Promise<string> {
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('meta', 'tokens')
    params.set('type', 'login')
    const parsed = JSON.parse(await AuthClient.request(params)) as LoginTokenReply
    if (parsed.query?.tokens?.logintoken === undefined || parsed.query?.tokens?.logintoken === null) {
      throw new Error('Received empty login token.')
    }
    AuthClient.loginToken = parsed.query.tokens.logintoken
    return AuthClient.loginToken
  }

  static async login(username: string, password: string, code: string, challenge: string,
    captchaId: string, captchaWord: string): Promise<LoginReply> {
    const token = challenge && AuthClient.loginToken ? AuthClient.loginToken : await AuthClient.token()
    const query = new Map<string, string>()
    query.set('action', 'clientlogin')
    query.set('rememberMe', '')
    const body = new Map<string, string>()
    body.set('username', username)
    body.set('password', password)
    if (!challenge) body.set('loginreturnurl', 'https://wikipedia.org/')
    body.set('logintoken', token)
    if (challenge === 'oath') body.set('OATHToken', code)
    if (challenge === 'email') body.set('token', code)
    if (challenge) body.set('logincontinue', 'true')
    if (captchaId) { body.set('captchaId', captchaId); body.set('captchaWord', captchaWord) }
    const encoded: string[] = []
    body.forEach((value, key) => encoded.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`))
    return JSON.parse(await AuthClient.request(query, true, encoded.join('&'))) as LoginReply
  }

  static async continueLogin(username: string, password: string, repeat: string, token: string,
    challenge: string, code: string): Promise<LoginReply> {
    const query = new Map<string, string>()
    query.set('action', 'clientlogin')
    query.set('rememberMe', '')
    const body = new Map<string, string>()
    body.set('username', username)
    body.set('password', password)
    body.set('retype', repeat)
    body.set('logintoken', token)
    body.set('logincontinue', 'true')
    if (challenge === 'oath') body.set('OATHToken', code)
    if (challenge === 'email') body.set('token', code)
    const encoded: string[] = []
    body.forEach((value, key) => encoded.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`))
    return JSON.parse(await AuthClient.request(query, true, encoded.join('&'))) as LoginReply
  }

  static async userInfo(): Promise<UserInfoReply> {
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('meta', 'userinfo')
    params.set('uiprop', 'groups|blockinfo|editcount|latestcontrib|hasmsg|options')
    params.set('assert', 'user')
    return JSON.parse(await AuthClient.request(params)) as UserInfoReply
  }

  static async createRequirements(): Promise<CreateRequirements> {
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('meta', 'authmanagerinfo|tokens')
    params.set('amirequestsfor', 'create')
    params.set('type', 'createaccount')
    return JSON.parse(await AuthClient.request(params)) as CreateRequirements
  }

  static async disclaimer(): Promise<string> {
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('meta', 'allmessages')
    params.set('amenableparser', '1')
    params.set('ammessages', 'hcaptcha-privacy-policy')
    const reply = JSON.parse(await AuthClient.request(params)) as DisclaimerReply
    return reply.query?.allmessages?.find(item => item.name === 'hcaptcha-privacy-policy' && !item.missing)?.content ?? ''
  }

  static async captchaReload(): Promise<string> {
    const params = new Map<string, string>()
    params.set('action', 'fancycaptchareload')
    const reply = JSON.parse(await AuthClient.request(params)) as CaptchaReply
    return reply.fancycaptchareload?.index ?? ''
  }

  static async loginChallenges(): Promise<LoginChallenges> {
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('meta', 'authmanagerinfo')
    params.set('amirequestsfor', 'login')
    return JSON.parse(await AuthClient.request(params)) as LoginChallenges
  }

  static async usernameAvailability(username: string): Promise<UserReply> {
    const params = new Map<string, string>()
    params.set('action', 'query')
    params.set('list', 'users')
    params.set('usprop', 'groups|cancreate')
    params.set('ususers', username)
    return JSON.parse(await AuthClient.request(params)) as UserReply
  }

  static async create(username: string, password: string, email: string, token: string,
    captchaId: string, captchaWord: string): Promise<CreateReply> {
    const query = new Map<string, string>()
    query.set('action', 'createaccount')
    query.set('createmessageformat', 'html')
    const body = new Map<string, string>()
    body.set('username', username)
    body.set('password', password)
    body.set('retype', password)
    body.set('createtoken', token)
    body.set('createreturnurl', 'https://wikipedia.org/')
    if (email) body.set('email', email)
    if (captchaId) { body.set('captchaId', captchaId); body.set('captchaWord', captchaWord) }
    const encoded: string[] = []
    body.forEach((value, key) => encoded.push(`${encodeURIComponent(key)}=${encodeURIComponent(value)}`))
    return JSON.parse(await AuthClient.request(query, true, encoded.join('&'))) as CreateReply
  }
}
