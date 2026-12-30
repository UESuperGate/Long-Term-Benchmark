import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementIconTitleSubtitleMolecule } from '../components/IconTitleSubtitleMolecule/IconTitleSubtitleMolecule'
import { ElementTextField } from '../components/TextField/TextField'
import { ElementPasswordVisibilityToggle } from '../components/PasswordVisibilityToggle/PasswordVisibilityToggle'
import { ElementButtonColumnMolecule } from '../components/ButtonColumnMolecule/ButtonColumnMolecule'
import { ElementButton } from '../components/Button/Button'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { elementTheme } from '../components/ElementTheme'
import { tintFilter } from '../components/IconTint'
import { LoginPasswordPageViewModel, LoginPasswordParams } from './viewmodel/LoginPasswordPageViewModel'

@Builder
export function LoginPasswordPageBuilder() { LoginPasswordPage() }

@ComponentV2
export struct LoginPasswordPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: LoginPasswordPageViewModel = new LoginPasswordPageViewModel()
  @Local passwordVisible: boolean = false

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private title(): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.screen_account_provider_signin_title').id, this.vm.serverName) ?? ''
  }

  private errorContent(): string {
    if (this.vm.error === 'invalid') return this.str($r('app.string.screen_login_error_invalid_credentials'))
    if (this.vm.error === 'deactivated') return this.str($r('app.string.screen_login_error_deactivated_account'))
    return this.str($r('app.string.error_unknown'))
  }

  private submit(): void {
    this.passwordVisible = false
    this.vm.submit()
  }

  @Builder
  private backButton() {
    ElementBackButton({ uiOnClick: () => this.pathStack.pop() })
  }

  @Builder
  private clearLogin() {
    Image($r('app.media.ic_compound_close')).width(24).height(24).supportSvg2(true)
      .colorFilter(tintFilter($r('app.color.compound_icon_secondary')))
      .accessibilityText($r('app.string.action_clear'))
      .accessibilityDescription($r('app.string.action_clear'))
      .onClick(() => this.vm.setLogin(''))
  }

  @Builder
  private togglePassword() {
    ElementPasswordVisibilityToggle({ visible: this.passwordVisible,
      onToggle: () => { this.passwordVisible = !this.passwordVisible } })
  }

  @Builder
  private fields() {
    ElementTextField({ label: this.str($r('app.string.screen_login_form_header')),
      placeholder: this.str($r('app.string.common_username')),
      value: this.vm.login, uiEnabled: !this.vm.loading, singleLine: true,
      trailingIcon: () => { if (this.vm.login.length > 0) this.clearLogin() },
      onValueChange: (value: string) => this.vm.setLogin(value) })
    ElementTextField({ placeholder: this.str($r('app.string.common_password')),
      value: this.vm.password, uiEnabled: !this.vm.loading, singleLine: true,
      visualTransformation: this.passwordVisible ? 'None' : 'Password',
      trailingIcon: () => { this.togglePassword() },
      onValueChange: (value: string) => this.vm.setPassword(value) })
      .margin({ top: 20 })
  }

  @Builder
  private continueButton() {
    ElementButton({ text: $r('app.string.action_continue'), fullWidth: true,
      showProgress: this.vm.loading, uiEnabled: this.vm.submitEnabled() || this.vm.loading,
      uiOnClick: () => this.submit() })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: '', navigationIcon: () => { this.backButton() } })
          Scroll() {
            Column() {
              ElementIconTitleSubtitleMolecule({ title: this.title(),
                subTitle: this.str($r('app.string.screen_login_subtitle')),
                iconStyle: $r('app.media.ic_compound_user_profile_solid') })
                .padding({ top: 20, left: 16, right: 16 })
              Column() { this.fields() }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: 40 })
            }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 20, right: 20, bottom: 24 })
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
          Column() {
            ElementButtonColumnMolecule({ content: () => { this.continueButton() } })
          }.width('100%').padding({ left: 36, right: 36, top: 24, bottom: 68 })
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.vm.error !== '') {
          ElementErrorDialog({ title: this.str($r('app.string.dialog_title_error')),
            content: this.errorContent(), onSubmit: () => this.vm.clearError(),
            onDismiss: () => this.vm.clearError() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as LoginPasswordParams)
      })
  }
}
