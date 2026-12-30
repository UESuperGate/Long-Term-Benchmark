import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { i18n } from '@kit.LocalizationKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { CaptchaHandler } from '../configuration/components/CaptchaHandler/CaptchaHandler'
import { mainShell } from '../launch/MainShell'
import { LoginPageViewModel } from './viewmodel/LoginPageViewModel'
import { LoginParams, AccountResult } from './model/LoginPage/LoginParams'
import { AuthClient } from './model/AuthClient'
import { WikiSite } from '../shared/WikiSite'

@Builder
export function LoginPageBuilder() {
  LoginPage()
}

@ComponentV2
export struct LoginPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: LoginPageViewModel = new LoginPageViewModel()
  @Local focused: string = ''
  private createFirst: boolean = false
  // TODO(data-layer) Use WikipediaApp's selected wiki language.
  private language: string = i18n.System.getSystemLanguage().split('-')[0]

  private message(text: Resource): void {
    this.getUIContext().getPromptAction().showToast({ message: text })
  }

  private openLink(resource: Resource): void {
    const host = this.getUIContext().getHostContext() as common.UIAbilityContext
    const url = host.resourceManager.getStringSync(resource.id).replace('%s', this.language)
    host.openLink(url).catch(() => this.message($r('app.string.error_network_error')))
  }

  private createAccount(): void {
    this.pathStack.pushPathByName('CreateAccountPage', { login_request_source: this.vm.source } as RoutePayload, (info: PopInfo) => {
      const result = info.result as AccountResult | undefined
      if (result?.resultCode === 1) {
        this.vm.username = result.createAccountResultUsername ?? ''
        this.vm.password = result.createAccountResultPassword ?? ''
        this.message($r('app.string.create_account_account_created_toast'))
        this.login()
      } else if (!result || result.resultCode === 2) {
        this.pathStack.pop(2)
      }
    })
  }

  private login(): void {
    this.vm.submit((reply: string) => {
      switch (reply) {
        case 'invalid':
          if (this.vm.invalidUsername) {
            this.getUIContext().getFocusController().requestFocus('login-user')
          } else if (this.vm.captchaRequired) {
            this.getUIContext().getFocusController().requestFocus('captcha-token')
          }
          break
        case 'success':
          AuthClient.setAccountName(this.vm.username)
          mainShell.accountName = this.vm.username
          mainShell.temporary = false
          this.pathStack.pop(1)
          break
        case 'reset':
          this.pathStack.pushPathByName('ResetPasswordPage', { userName: this.vm.username, token: this.vm.token } as RoutePayload,
            (info: PopInfo) => {
              if (info.result === true) {
                this.pathStack.pop(1)
              }
            })
          break
        case 'email':
        case 'oath':
          this.message(reply === 'email' ? $r('app.string.login_email_auth_hint') : $r('app.string.login_2fa_hint'))
          setTimeout(() => this.getUIContext().getFocusController().requestFocus('login-code'), 0)
          break
        case 'failed':
        case 'hcaptcha':
          this.message($r('app.string.error_unknown'))
          break
      }
    }).catch(() => this.message($r('app.string.error_network_error')))
  }

  private value(field: string): string {
    return field === 'user' ? this.vm.username : field === 'password' ? this.vm.password : this.vm.code
  }

  private raised(field: string): boolean {
    return this.focused === field || this.value(field).length > 0
  }

  @Builder
  field(field: string, hint: Resource) {
    Stack({ alignContent: Alignment.TopStart }) {
      TextInput({ text: this.value(field) })
        .id('login-' + field)
        .accessibilityText(hint)
        .accessibilityDescription(hint)
        .type(field === 'password' ? InputType.Password : InputType.Normal)
        .showPasswordIcon(field === 'password')
        .enterKeyType(field === 'user' ? EnterKeyType.Next : EnterKeyType.Done)
        .fontSize(16).fontColor(wikiTheme.primary).height(56).width('100%')
        .padding({ left: 16, right: 16, top: 18 })
        .backgroundColor(wikiTheme.background)
        .borderRadius({ topLeft: 4, topRight: 4 })
        .borderWidth({ bottom: this.focused === field ? 2 : 1 })
        .borderColor(field === 'user' && this.vm.invalidUsername ? $r('app.color.red700') :
          this.focused === field ? wikiTheme.progressive : wikiTheme.placeholder)
        .onFocus(() => { this.focused = field })
        .onBlur(() => { this.focused = '' })
        .onChange((text: string) => {
          if (field === 'user') {
            this.vm.username = text
          } else if (field === 'password') {
            this.vm.password = text
          } else {
            this.vm.code = text
          }
        })
        .onSubmit(() => {
          if (field === 'user') {
            this.getUIContext().getFocusController().requestFocus('login-password')
          } else if (field === 'password') {
            this.login()
          }
        })
      Text(hint).fontSize(this.raised(field) ? 12 : 16)
        .fontColor(this.focused === field ? wikiTheme.progressive : wikiTheme.placeholder)
        .margin({ left: 16, top: this.raised(field) ? 6 : 18 })
        .animation({ duration: 150 }).hitTestBehavior(HitTestMode.None)
    }.width('100%').margin({ top: field === 'user' ? 0 : 8 })
  }

  @Builder
  separator() {
    Divider().strokeWidth(0.5).color(wikiTheme.border).margin({ top: 8, bottom: 8 })
  }

  @Builder
  footer() {
    Row() {
      Text($r('app.string.login_forgot_password')).fontSize(14).fontColor(wikiTheme.progressive)
        .padding(5).onClick(() => this.openLink($r('app.string.forget_password_link')))
      Text($r('app.string.login_footer_bullet')).fontSize(14).fontColor(wikiTheme.primary)
        .padding({ left: 3, right: 3 })
      Text($r('app.string.privacy_policy_description')).fontSize(14).fontColor(wikiTheme.progressive)
        .padding(5).onClick(() => this.openLink($r('app.string.privacy_policy_url')))
    }.width('100%').justifyContent(FlexAlign.Center).margin({ top: 3 })
    if (mainShell.temporary) {
      Divider().strokeWidth(0.5).color(wikiTheme.border).margin({ top: 16 })
      Row({ space: 12 }) {
        Image($r('app.media.ic_temp_account')).width(24).height(24)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
        Column() {
          HtmlText({
            text: this.getUIContext().getHostContext()?.resourceManager
              .getStringSync($r('app.string.temp_account_login_status').id, mainShell.accountName) ?? '',
            color: wikiTheme.secondary, lineHeight: 21
          })
        }.layoutWeight(1)
      }.width('100%').padding({ left: 12, top: 16, bottom: 16 })
    }
  }

  @Builder
  inputs() {
    Column() {
      this.field('user', $r('app.string.login_username_hint'))
      if (this.vm.invalidUsername) {
        Text($r('app.string.create_account_username_error')).fontColor($r('app.color.red700'))
          .fontSize(12).width('100%').padding({ left: 16, top: 4 })
      }
      this.field('password', $r('app.string.login_password_hint'))
      if (this.vm.challenge) {
        if (this.vm.challenge === 'email') {
          this.field('code', $r('app.string.login_email_auth_hint'))
        } else {
          this.field('code', $r('app.string.login_2fa_hint'))
        }
      }
    }.width('100%').padding({ left: 16, right: 16, top: 16 })
  }

  @Builder
  form() {
    Column() {
      this.inputs()
      if (this.vm.captchaSource) {
        CaptchaHandler({
          wiki: 'https://' + this.language + '.wikipedia.org',
          prevTitle: this.getUIContext().getHostContext()?.resourceManager
            .getStringSync($r('app.string.login_activity_title').id) ?? '',
          isModal: false, source: this.vm.captchaSource, token: this.vm.captcha,
          errorText: this.vm.captchaRequired ? $r('app.string.edit_section_captcha_hint') : undefined,
          onTokenChange: (value: string) => { this.vm.captcha = value },
          onRefresh: () => this.vm.refreshCaptcha().catch(() => this.message($r('app.string.error_network_error')))
        }).margin({ top: -8, bottom: -8 })
      }
      this.actions()
    }.width('100%')
  }

  @Builder
  actions() {
    Column() {
      Button(this.vm.loading ? $r('app.string.login_in_progress_dialog_message') : $r('app.string.menu_login'))
        .width('100%').constraintSize({ minHeight: 40 }).fontSize(16).fontColor($r('app.color.white'))
        .backgroundColor(wikiTheme.progressive).margin({ top: 12, bottom: 4 })
        .enabled(this.vm.valid() && !this.vm.loading).opacity(this.vm.valid() ? 1 : 0.5)
        .onClick(() => this.login())
      this.separator()
      Text($r('app.string.login_dont_have_account')).fontColor(wikiTheme.secondary).fontSize(14).margin({ top: 16 })
      Button($r('app.string.login_join_wikipedia')).width('100%').constraintSize({ minHeight: 40 })
        .fontSize(16).fontColor(wikiTheme.progressive).backgroundColor(wikiTheme.background)
        .margin({ top: 4, bottom: 4 }).onClick(() => this.createAccount())
      this.separator()
      this.footer()
    }.width('100%').padding({ left: 16, right: 16 })
  }

  build() {
    NavDestination() {
      if (this.vm.error) {
        Column() {
          WikiErrorView({
            errorType: this.vm.error,
            retryClickListener: () => { this.vm.error = '' },
            backClickListener: () => { this.pathStack.pop(2) }
          })
        }.height('100%').width('100%').justifyContent(FlexAlign.Center)
      } else {
        Column() {
          WikiTopAppBar({
            title: $r('app.string.login_activity_title'), elevation: 4,
            onNavigationClick: () => { this.pathStack.pop(2) }
          })
          Stack({ alignContent: Alignment.TopStart }) {
            Scroll() {
              this.form()
            }.width('100%').height('100%').align(Alignment.TopStart)
            if (this.vm.loading) {
              Progress({ value: 100, type: ProgressType.Linear }).width('100%').color(wikiTheme.progressive)
                .style({ strokeWidth: 4, enableScanEffect: true }).hitTestBehavior(HitTestMode.None)
            }
          }.layoutWeight(1).width('100%')
        }.width('100%').height('100%')
      }
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      AuthClient.site = new WikiSite(this.language)
      this.createFirst = this.vm.initialize(ctx.pathInfo.param as LoginParams | undefined)
    })
    .onShown(() => {
      if (this.createFirst) {
        this.createFirst = false
        this.createAccount()
      }
    })
    .onHidden(() => this.vm.cancel())
    .onBackPressed(() => {
      this.pathStack.pop(2)
      return true
    })
  }
}
