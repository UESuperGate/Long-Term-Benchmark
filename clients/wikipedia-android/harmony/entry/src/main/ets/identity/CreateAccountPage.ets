import { common } from '@kit.AbilityKit'
import { i18n } from '@kit.LocalizationKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { withAlphaOf } from '../configuration/ThemeColor'
import { tintFilter } from '../configuration/IconTint'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { CaptchaHandler } from '../configuration/components/CaptchaHandler/CaptchaHandler'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { mainShell } from '../launch/MainShell'
import { AccountRequest, AccountResult } from './model/CreateAccountPage/AccountResult'
import { CreateAccountPageViewModel } from './viewmodel/CreateAccountPageViewModel'
import { AuthClient } from './model/AuthClient'
import { WikiSite } from '../shared/WikiSite'

@Builder
export function CreateAccountPageBuilder() {
  CreateAccountPage()
}

@ComponentV2
export struct CreateAccountPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: CreateAccountPageViewModel = new CreateAccountPageViewModel()
  @Local focused: string = ''
  // TODO(data-layer) Use the selected wiki language once available.
  private language: string = i18n.System.getSystemLanguage().split('-')[0]

  aboutToDisappear(): void {
    this.vm.dispose()
  }

  private open(url: string): void {
    const host = this.getUIContext().getHostContext() as common.UIAbilityContext
    if (/^https?:\/\//i.test(url)) {
      host.openLink(url).catch(() => this.vm.message($r('app.string.error_network_error')))
    }
  }

  private finish(result: AccountResult): void {
    this.getUIContext().getFocusController().clearFocus()
    this.pathStack.pop(result)
  }

  private back(): void {
    if (!this.vm.askEmail) {
      if (this.vm.challenge) {
        this.vm.cancel()
      } else {
        this.finish({ resultCode: 2 })
      }
    }
  }

  private create(): void {
    this.getUIContext().getFocusController().clearFocus()
    this.vm.submit((result: AccountResult) => this.finish(result)).catch((error: Error) => { this.vm.failure = String(error) })
  }

  private validate(): void {
    if (this.vm.validate()) {
      this.create()
    } else if (this.vm.askEmail) {
      this.getUIContext().getFocusController().clearFocus()
    } else {
      this.getUIContext().getFocusController().requestFocus('create-' + this.vm.field)
    }
  }

  private invalid(key: string): boolean {
    return this.vm.field === key || (key === 'username' && this.vm.unavailable)
  }

  @Builder
  inputField(key: string, hint: Resource, value: string, kind: InputType) {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        TextInput({ text: value, placeholder: this.focused === key ? '' : hint })
          .id('create-' + key).type(kind).showPasswordIcon(kind === InputType.Password)
          .enterKeyType(key === 'email' ? EnterKeyType.Done : EnterKeyType.Next)
          .height(56).width('100%').borderRadius({ topLeft: 4, topRight: 4 })
          .padding({ left: 16, right: 16, top: this.focused === key || value.length > 0 ? 16 : 0 })
          .fontSize(16).fontColor(wikiTheme.primary).placeholderColor(wikiTheme.placeholder)
          .backgroundColor(wikiTheme.background)
          .borderWidth({ bottom: this.focused === key ? 2 : 1 })
          .borderColor(this.invalid(key) ? $r('app.color.red700') :
            (this.focused === key ? wikiTheme.progressive : wikiTheme.inactive))
          .onFocus(() => { this.focused = key })
          .onBlur(() => { this.focused = '' })
          .onChange((text: string) => this.vm.change(key, text))
          .onSubmit(() => {
            if (key !== 'email') {
              this.getUIContext().getFocusController().requestFocus('create-' +
                (key === 'username' ? 'password' : key === 'password' ? 'repeat' : 'email'))
            }
          })
        if (this.focused === key || value.length > 0) {
          Text(hint).fontSize(12).margin({ left: 16, top: 8 })
            .fontColor(this.invalid(key) ? $r('app.color.red700') :
              (this.focused === key ? wikiTheme.progressive : wikiTheme.placeholder))
            .hitTestBehavior(HitTestMode.None)
        }
      }
      if (this.invalid(key)) {
        Text(key === 'username' && this.vm.unavailable ?
          $r('app.string.create_account_name_unavailable', this.vm.username) : this.vm.error)
          .fontSize(12).fontColor($r('app.color.red700')).padding({ left: 16, top: 4, right: 16 })
      }
    }.alignItems(HorizontalAlign.Start).width('100%').margin({ top: key === 'username' ? 0 : 8 })
  }

  @Builder
  separator() {
    Divider().color(wikiTheme.border).strokeWidth(0.5).margin({ top: 8, bottom: 8 })
  }

  @Builder
  footer() {
    this.separator()
    if (this.vm.disclaimer.length > 0) {
      HtmlText({ text: this.vm.disclaimer, textAlign: TextAlign.Center,
        linkInteractionListener: (url: string) => this.open(url) }).padding({ left: 21, right: 21, top: 5, bottom: 5 })
    }
    Row() {
      Text($r('app.string.login_forgot_password')).fontColor(wikiTheme.progressive).fontSize(14).padding(5)
        .onClick(() => this.open(this.getUIContext().getHostContext()!.resourceManager
          .getStringSync($r('app.string.forget_password_link').id, this.language)))
      Text($r('app.string.login_footer_bullet')).fontSize(14).fontColor(wikiTheme.primary).padding({ left: 3, right: 3 })
      Text($r('app.string.privacy_policy_description')).fontColor(wikiTheme.progressive).fontSize(14).padding(5)
        .onClick(() => this.open(this.getUIContext().getHostContext()!.resourceManager
          .getStringSync($r('app.string.privacy_policy_url').id)))
    }.margin({ top: 3 })
    if (mainShell.temporary) {
      Divider().color(wikiTheme.border).strokeWidth(0.5).margin({ top: 16 })
      Row({ space: 12 }) {
        Image($r('app.media.ic_temp_account')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.secondary))
        Column() {
          HtmlText({ text: this.getUIContext().getHostContext()!.resourceManager
            .getStringSync($r('app.string.temp_account_login_status').id, mainShell.accountName),
            color: wikiTheme.secondary })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').padding({ left: 12, top: 16, bottom: 16 })
    }
  }

  @Builder
  form() {
    Column() {
      this.inputField('username', $r('app.string.create_account_username_hint'), this.vm.username, InputType.Normal)
      this.inputField('password', $r('app.string.account_creation_password_hint'), this.vm.password, InputType.Password)
      this.inputField('repeat', $r('app.string.create_account_password_repeat_hint'), this.vm.repeat, InputType.Password)
      this.inputField('email', $r('app.string.create_account_email_hint'), this.vm.email, InputType.Email)
      Text($r('app.string.email_recommendation_message')).fontSize(12).fontColor(wikiTheme.secondary)
        .width('100%').padding({ left: 4 })
      Button($r('app.string.create_account_next')).width('100%').height(40).margin({ top: 12, bottom: 4 })
        .fontSize(16).fontColor($r('app.color.white')).backgroundColor(wikiTheme.progressive)
        .enabled(this.vm.enabled()).opacity(this.vm.enabled() ? 1 : 0.5).onClick(() => this.validate())
      this.separator()
      Text($r('app.string.create_account_already_have')).margin({ top: 16 }).fontColor(wikiTheme.secondary).fontSize(14)
      Button($r('app.string.create_account_login')).width('100%').height(40).margin({ top: 4, bottom: 4 })
        .fontSize(16).fontColor(wikiTheme.progressive).backgroundColor(wikiTheme.background)
        .onClick(() => this.finish({ resultCode: 3 }))
      this.footer()
    }.width('100%').padding({ top: 16, left: 16, right: 16 })
  }

  @Builder
  emailDialog() {
    Column() {
      Scroll() {
        Column({ space: 16 }) {
          Text($r('app.string.email_recommendation_dialog_title')).fontSize(24).fontColor(wikiTheme.primary).width('100%')
          HtmlText({ text: this.getUIContext().getHostContext()!.resourceManager
            .getStringSync($r('app.string.email_recommendation_dialog_message').id), color: wikiTheme.secondary })
          Text($r('app.string.email_recommendation_dialog_create_without_email_action'))
            .fontColor(wikiTheme.progressive).fontSize(14).fontWeight(FontWeight.Medium).padding(8)
            .onClick(() => this.create())
          Text($r('app.string.email_recommendation_dialog_create_with_email_action'))
            .fontColor(wikiTheme.progressive).fontSize(14).fontWeight(FontWeight.Medium).padding(8)
            .onClick(() => {
              this.vm.askEmail = false
              this.getUIContext().getFocusController().requestFocus('create-email')
            })
        }.alignItems(HorizontalAlign.End).padding(24).width('100%')
      }.constraintSize({ maxWidth: 560 }).backgroundColor(wikiTheme.paper).borderRadius(28)
    }.width('100%').height('100%').padding(24).justifyContent(FlexAlign.Center)
    .backgroundColor(withAlphaOf($r('app.color.black'), 0.32))
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          WikiTopAppBar({ title: $r('app.string.create_account_activity_title'), onNavigationClick: () => this.back() })
          Scroll() {
            if (this.vm.challenge) {
              CaptchaHandler({
                token: this.vm.answer, source: this.vm.captchaSource, loading: this.vm.busy,
                submitButtonText: this.vm.busy ? $r('app.string.dialog_create_account_checking_progress') :
                  $r('app.string.create_account_button'),
                onTokenChange: (value: string) => { this.vm.answer = value },
                 onSubmit: () => this.validate(), onRefresh: () => {
                   this.vm.refresh().catch((error: Error) => { this.vm.failure = String(error) })
                 },
                onRequestAccount: () => this.open(this.getUIContext().getHostContext()!.resourceManager
                  .getStringSync($r('app.string.android_app_request_an_account_url').id))
              }).enabled(!this.vm.busy)
            } else {
              this.form()
            }
          }.layoutWeight(1).width('100%').align(Alignment.TopStart)
        }.width('100%').height('100%').enabled(!this.vm.askEmail && !this.vm.failure)
        if (this.vm.busy) {
          Progress({ value: 100, total: 100, type: ProgressType.Linear }).style({ enableScanEffect: true })
            .width('100%').margin({ top: 64 }).color(wikiTheme.progressive)
        }
        if (this.vm.failure) {
          Column() {
            WikiErrorView({ errorType: this.vm.failure,
              backClickListener: () => { this.vm.failure = ''; this.vm.refresh().catch((error: Error) => { this.vm.failure = String(error) }) },
              retryClickListener: () => { this.vm.failure = '' } })
          }.width('100%').height('100%').backgroundColor(wikiTheme.paper).justifyContent(FlexAlign.Center)
        }
        if (this.vm.notice) {
          Row() {
            Text(this.vm.notice).layoutWeight(1).fontSize(14).fontColor(wikiTheme.paper)
            if (this.vm.blocked) {
              Text($r('app.string.create_account_ip_block_details')).fontColor(wikiTheme.paper).fontSize(14)
                .padding(8).onClick(() => this.open(this.getUIContext().getHostContext()!.resourceManager
                  .getStringSync($r('app.string.create_account_ip_block_help_url').id)))
            }
          }.width('100%').padding(16).backgroundColor(wikiTheme.primary)
          .position({ bottom: 0, left: 0 })
        }
        if (this.vm.askEmail) {
          this.emailDialog()
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as AccountRequest | undefined
      this.vm.requestSource = params?.login_request_source ?? ''
      AuthClient.site = new WikiSite(this.language)
      this.vm.initialize().catch((error: Error) => { this.vm.failure = String(error) })
    })
    .onBackPressed(() => {
      this.back()
      return true
    })
  }
}
