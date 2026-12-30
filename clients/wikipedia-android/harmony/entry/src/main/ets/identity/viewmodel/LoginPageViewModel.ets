import { LoginParams } from '../model/LoginPage/LoginParams'
import { nonEmptyValidator } from '../../configuration/components/NonEmptyValidator/NonEmptyValidator'
import { AuthClient } from '../model/AuthClient'

@ObservedV2
export class LoginPageViewModel {
  @Trace username: string = ''
  @Trace password: string = ''
  @Trace code: string = ''
  @Trace challenge: string = ''
  @Trace captcha: string = ''
  @Trace captchaSource: string = ''
  private captchaId: string = ''
  @Trace invalidUsername: boolean = false
  @Trace captchaRequired: boolean = false
  @Trace loading: boolean = false
  @Trace error: string = ''
  source: string = ''
  token: string = ''

  initialize(params?: LoginParams): boolean {
    this.source = params?.login_request_source ?? ''
    this.token = params?.token ?? ''
    return !params?.accountAuthenticatorResponse && (params?.create_account_first ?? true)
  }

  valid(): boolean {
    const visible = [this.username, this.password]
    if (this.challenge.length > 0) {
      visible.push(this.code)
    }
    return nonEmptyValidator(visible)
  }

  async refreshCaptcha(): Promise<void> {
    this.captcha = ''
    this.captchaRequired = false
    this.captchaId = await AuthClient.captchaReload()
    this.captchaSource = `${AuthClient.site.origin()}/w/index.php?title=Special:Captcha/image&wpCaptchaId=${encodeURIComponent(this.captchaId)}`
  }

  cancel(): void {
    this.loading = false
  }

  async submit(done: (response: string) => void): Promise<void> {
    if (this.loading || !this.valid()) {
      return
    }
    this.invalidUsername = /[#<>\[\]|{}\/@]/.test(this.username)
    this.captchaRequired = !this.invalidUsername && !!this.captchaSource && !this.captcha
    if (this.invalidUsername || this.captchaRequired) {
      done('invalid')
      return
    }
    this.loading = true
    try {
      const result = await AuthClient.login(this.username, this.password, this.code,
        this.challenge, this.captchaId, this.captcha)
      const login = result.clientlogin
      this.token = AuthClient.currentToken()
      let reply = 'failed'
      if (login?.status === 'PASS') {
        await AuthClient.userInfo()
        this.username = login.username ?? this.username
        reply = 'success'
      } else if (login?.status === 'UI') {
        const requests = login.requests ?? []
        if (requests.some(item => (item.id ?? '').includes('PasswordAuthenticationRequest'))) reply = 'reset'
        else if (requests.some(item => (item.id ?? '').includes('TOTP'))) reply = 'oath'
        else if (requests.some(item => (item.id ?? '').includes('Email'))) reply = 'email'
        else if (requests.some(item => (item.id ?? '').toLowerCase().includes('captcha'))) {
          const challenges = await AuthClient.loginChallenges()
          const requirements = challenges.query?.authmanagerinfo?.requests ?? []
          this.captchaId = requirements.find(item => !!item.fields?.captchaId)?.fields?.captchaId?.value ?? ''
          if (this.captchaId) {
            this.captchaSource = `${AuthClient.site.origin()}/w/index.php?title=Special:Captcha/image&wpCaptchaId=${encodeURIComponent(this.captchaId)}`
            reply = 'captcha'
          }
        }
        if (reply === 'oath' || reply === 'email') {
          this.challenge = reply
          this.code = ''
        }
      } else {
        this.error = login?.message ?? login?.messagecode ?? 'failed'
        if ((login?.messagecode ?? '').includes('captcha')) {
          const challenges = await AuthClient.loginChallenges()
          const requirements = challenges.query?.authmanagerinfo?.requests ?? []
          this.captchaId = requirements.find(item => !!item.fields?.captchaId)?.fields?.captchaId?.value ?? ''
          if (this.captchaId) {
            this.captchaSource = `${AuthClient.site.origin()}/w/index.php?title=Special:Captcha/image&wpCaptchaId=${encodeURIComponent(this.captchaId)}`
            reply = 'captcha'
          }
        }
      }
      done(reply)
    } catch (error) {
      this.error = String(error)
      done('offline')
    } finally {
      this.loading = false
    }
  }
}
