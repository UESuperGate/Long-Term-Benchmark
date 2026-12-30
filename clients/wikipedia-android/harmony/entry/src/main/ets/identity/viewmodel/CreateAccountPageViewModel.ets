import { nonEmptyValidator } from '../../configuration/components/NonEmptyValidator/NonEmptyValidator'
import { AccountResult } from '../model/CreateAccountPage/AccountResult'
import { AuthClient } from '../model/AuthClient'

@ObservedV2
export class CreateAccountPageViewModel {
  @Trace username: string = ''
  @Trace password: string = ''
  @Trace repeat: string = ''
  @Trace email: string = ''
  @Trace field: string = ''
  @Trace error: ResourceStr = ''
  @Trace unavailable: boolean = false
  @Trace notice: ResourceStr = ''
  @Trace blocked: boolean = false
  @Trace askEmail: boolean = false
  @Trace busy: boolean = false
  @Trace challenge: boolean = false
  @Trace answer: string = ''
  @Trace failure: string = ''
  requestSource: string = ''
  private verifyTimer: number = -1
  private noticeTimer: number = -1

  @Trace disclaimer: string = ''
  @Trace captchaSource: ResourceStr = ''
  private createToken: string = ''
  private captchaId: string = ''

  async initialize(): Promise<void> {
    try {
      const requirements = await AuthClient.createRequirements()
      this.createToken = requirements.query?.tokens?.createaccounttoken ?? ''
      const requests = requirements.query?.authmanagerinfo?.requests ?? []
      this.captchaId = requests.find(item => !!item.fields?.captchaId)?.fields?.captchaId?.value ?? ''
      if (this.captchaId) {
        this.captchaSource = `${AuthClient.site.origin()}/w/index.php?title=Special:Captcha/image&wpCaptchaId=${encodeURIComponent(this.captchaId)}`
      }
      this.disclaimer = await AuthClient.disclaimer()
    } catch (error) {
      this.failure = String(error)
    }
  }

  enabled(): boolean {
    return !this.busy && nonEmptyValidator([this.username, this.password])
  }

  change(key: string, value: string): void {
    switch (key) {
      case 'username':
        this.username = value
        this.unavailable = false
        if (this.field === key) {
          this.field = ''
        }
        clearTimeout(this.verifyTimer)
        if (value.length > 0) {
          this.verifyTimer = setTimeout(() => {
            AuthClient.usernameAvailability(value).then(reply => {
              if (this.username !== value) return
              const user = reply.query?.users?.[0]
              this.unavailable = user ? user.cancreate !== true : false
              if (user?.cancreateerror?.[0]?.code?.includes('blocked')) {
                this.message($r('app.string.create_account_ip_block_message'), true)
              }
            }).catch(() => { this.unavailable = false })
          }, 1000)
        }
        break
      case 'password': this.password = value; break
      case 'repeat': this.repeat = value; break
      case 'email': this.email = value; break
    }
  }

  message(text: ResourceStr, blocked: boolean = false): void {
    this.notice = text
    this.blocked = blocked
    clearTimeout(this.noticeTimer)
    this.noticeTimer = setTimeout(() => { this.notice = '' }, 5000)
  }

  validate(): boolean {
    this.field = ''
    this.unavailable = false
    if (/[#<>\[\]|{}\/@]/.test(this.username)) {
      this.field = 'username'
      this.error = $r('app.string.create_account_username_error')
    } else if (this.password.length < 8) {
      this.field = 'password'
      this.error = $r('app.string.create_account_password_error')
    } else if (this.password.toLowerCase() === this.username.toLowerCase()) {
      this.field = 'password'
      this.error = $r('app.string.create_account_password_is_username')
    } else if (this.password !== this.repeat) {
      this.field = 'repeat'
      this.error = $r('app.string.create_account_passwords_mismatch_error')
    } else if (!this.email) {
      this.askEmail = true
    } else if (!/^[a-zA-Z0-9+._%\-]{1,256}@[a-zA-Z0-9][a-zA-Z0-9\-]{0,64}(\.[a-zA-Z0-9][a-zA-Z0-9\-]{0,25})+$/.test(this.email)) {
      this.field = 'email'
      this.error = $r('app.string.create_account_email_error')
    }
    return !this.field && !this.askEmail
  }

  async submit(done: (result: AccountResult) => void): Promise<void> {
    this.askEmail = false
    if (this.busy || (this.challenge && !nonEmptyValidator([this.answer]))) {
      return
    }
    this.busy = true
    try {
      if (!this.createToken) await this.initialize()
      if (!this.createToken) throw new Error('Empty create account token')
      const reply = await AuthClient.create(this.username, this.password, this.email,
        this.createToken, this.captchaId, this.answer)
      if (reply.createaccount?.status === 'PASS') {
        const result: AccountResult = { resultCode: 1,
          createAccountResultUsername: reply.createaccount.username ?? this.username,
          createAccountResultPassword: this.password }
        done(result)
      } else {
        this.failure = reply.createaccount?.messagecode ?? 'generic'
        this.error = reply.createaccount?.message ?? this.failure
        if (this.captchaId) this.challenge = true
      }
    } catch (error) {
      this.failure = String(error)
    } finally { this.busy = false }
  }

  async refresh(): Promise<void> {
    this.answer = ''
    try {
      this.captchaId = await AuthClient.captchaReload()
      this.captchaSource = `${AuthClient.site.origin()}/w/index.php?title=Special:Captcha/image&wpCaptchaId=${encodeURIComponent(this.captchaId)}`
    } catch (error) { this.failure = String(error) }
  }

  cancel(): void {
    this.busy = false
    this.answer = ''
    this.challenge = false
    this.failure = ''
  }

  dispose(): void {
    this.cancel()
    clearTimeout(this.verifyTimer)
    clearTimeout(this.noticeTimer)
  }
}
