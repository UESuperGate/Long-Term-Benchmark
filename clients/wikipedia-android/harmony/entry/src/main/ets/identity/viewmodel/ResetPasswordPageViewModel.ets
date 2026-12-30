import { nonEmptyValidator } from '../../configuration/components/NonEmptyValidator/NonEmptyValidator'
import { AuthClient } from '../model/AuthClient'

export interface ResetParams {
  userName?: string
  token?: string
}

@ObservedV2
export class ResetPasswordPageViewModel {
  @Trace password: string = ''
  @Trace repeat: string = ''
  @Trace code: string = ''
  @Trace challenge: string = ''
  @Trace errorType: string = ''
  @Trace passwordError?: Resource
  @Trace repeatError?: Resource
  @Trace loading: boolean = false
  @Trace buttonLabel: Resource = $r('app.string.reset_password_button')
  private userName: string = ''
  private token: string = ''

  init(params?: ResetParams): void {
    this.userName = params?.userName ?? ''
    this.token = params?.token ?? ''
  }

  filled(): boolean {
    return nonEmptyValidator([this.password, this.repeat])
  }

  stop(): void {
    this.loading = false
    this.buttonLabel = $r('app.string.menu_login')
  }

  async submit(focus: (id: string) => void, notify: (message: Resource) => void, success: () => void): Promise<void> {
    if (this.loading) {
      return
    }
    this.passwordError = undefined
    this.repeatError = undefined
    // CreateAccountActivity.validateInput returns INVALID_USERNAME before password checks.
    if (!/[#<>\[\]|{}\/@]/.test(this.userName)) {
      if (this.password.length < 8) {
        this.passwordError = $r('app.string.create_account_password_error')
      } else if (this.password.toLowerCase() === this.userName.toLowerCase()) {
        this.passwordError = $r('app.string.create_account_password_is_username')
      } else if (this.password !== this.repeat) {
        this.repeatError = $r('app.string.create_account_passwords_mismatch_error')
      }
      if (this.passwordError || this.repeatError) {
        focus(this.passwordError ? 'resetPassword' : 'resetRepeat')
        return
      }
    }
    this.loading = true
    this.buttonLabel = $r('app.string.login_in_progress_dialog_message')
    try {
      const reply = await AuthClient.continueLogin(this.userName, this.password, this.repeat,
        this.token, this.challenge, this.code)
      const result = reply.clientlogin
      if (result?.status === 'PASS') {
        await AuthClient.userInfo()
        this.stop()
        success()
        return
      }
      this.stop()
      if (result?.status === 'UI') {
        const requests = result.requests ?? []
        this.challenge = requests.some(item => (item.id ?? '').includes('EmailAuth')) ? 'email' : 'oath'
        this.code = ''
        notify(this.challenge === 'email' ? $r('app.string.login_email_auth_hint') : $r('app.string.login_2fa_hint'))
      } else {
        notify($r('app.string.error_message_generic'))
      }
    } catch (error) {
      this.stop()
      this.errorType = String(error)
    }
  }
}
