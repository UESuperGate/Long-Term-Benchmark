import { wikiTheme } from '../configuration/WikiTheme'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { ResetParams, ResetPasswordPageViewModel } from './viewmodel/ResetPasswordPageViewModel'

@Builder
export function ResetPasswordPageBuilder() {
  ResetPasswordPage()
}

@ComponentV2
export struct ResetPasswordPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ResetPasswordPageViewModel = new ResetPasswordPageViewModel()
  @Local activeField: string = ''
  @Local progressOffset: number = -35

  private submit(): void {
    this.vm.submit((id: string) => {
      this.getUIContext().getFocusController().requestFocus(id)
    }, (message: Resource) => {
      this.getUIContext().getFocusController().clearFocus()
      this.getUIContext().getPromptAction().showToast({ message: message })
    }, () => {
      this.getUIContext().getFocusController().clearFocus()
      this.pathStack.pop(true, true)
    }).catch((error: Error) => { this.vm.errorType = String(error) })
  }

  private value(id: string): string {
    return id === 'resetPassword' ? this.vm.password : (id === 'resetRepeat' ? this.vm.repeat : this.vm.code)
  }

  private hint(id: string): Resource {
    if (id === 'resetCode') {
      return this.vm.challenge === 'email' ? $r('app.string.login_email_auth_hint') : $r('app.string.login_2fa_hint')
    }
    return id === 'resetPassword' ? $r('app.string.reset_password_hint') :
      $r('app.string.create_account_password_repeat_hint')
  }

  private error(id: string): Resource | undefined {
    return id === 'resetPassword' ? this.vm.passwordError : (id === 'resetRepeat' ? this.vm.repeatError : undefined)
  }

  @Builder
  field(id: string) {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        TextInput({ text: this.value(id), placeholder: this.value(id) || this.activeField === id ? '' : this.hint(id) })
          .id(id)
          .width('100%').height(56)
          .backgroundColor(wikiTheme.background)
          .borderRadius({ topLeft: 4, topRight: 4 })
          .padding({ left: 16, right: 12, top: this.value(id) || this.activeField === id ? 16 : 0 })
          .fontColor(wikiTheme.primary).fontSize(id === 'resetCode' ? 18 : 16)
          .placeholderColor(wikiTheme.placeholder)
          .type(id === 'resetCode' ? InputType.ONE_TIME_CODE : InputType.Password)
          .showPasswordIcon(id !== 'resetCode')
          .enableAutoFill(false)
          .enterKeyType(EnterKeyType.Done)
          .onSubmit(() => {
            if (id === 'resetPassword') {
              this.submit()
            }
          })
          .onFocus(() => { this.activeField = id })
          .onBlur(() => {
            if (this.activeField === id) {
              this.activeField = ''
            }
          })
          .onChange((text: string) => {
            if (id === 'resetPassword') {
              this.vm.password = text
            } else if (id === 'resetRepeat') {
              this.vm.repeat = text
            } else {
              this.vm.code = text
            }
          })
          .accessibilityText(this.hint(id)).accessibilityDescription(this.hint(id))
        if (this.value(id) || this.activeField === id) {
          Text(this.hint(id)).fontSize(12)
            .fontColor(this.error(id) ? $r('app.color.red700') :
              (this.activeField === id ? wikiTheme.progressive : wikiTheme.placeholder))
            .margin({ left: 16, top: 6 }).hitTestBehavior(HitTestMode.None)
        }
      }.width('100%')
      Divider().strokeWidth(this.activeField === id ? 2 : 1)
        .color(this.error(id) ? $r('app.color.red700') :
          (this.activeField === id ? wikiTheme.progressive : wikiTheme.placeholder))
      if (this.error(id)) {
        Text(this.error(id) ?? '').fontSize(12).fontColor($r('app.color.red700')).margin({ top: 4, left: 16 })
      }
    }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: 8 })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          WikiTopAppBar({
            title: $r('app.string.reset_password_title'),
            elevation: 4,
            onNavigationClick: () => { this.pathStack.pop() }
          }).zIndex(1)
          Scroll() {
            Column() {
              Text($r('app.string.reset_password_description')).width('100%')
                .fontColor(wikiTheme.primary).fontSize(16).lineHeight(24).margin({ bottom: 32 })
              this.field('resetPassword')
              this.field('resetRepeat')
              if (this.vm.challenge) {
                this.field('resetCode')
              }
              Button(this.vm.buttonLabel, { type: ButtonType.Capsule })
                .width('100%').height(40).margin({ top: 12, bottom: 4 })
                .fontSize(16).fontColor($r('app.color.white')).backgroundColor(wikiTheme.progressive)
                .enabled(this.vm.filled() && !this.vm.loading)
                .opacity(this.vm.filled() ? 1 : 0.5)
                .onClick(() => { this.submit() })
            }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
          }.layoutWeight(1).width('100%').align(Alignment.TopStart)
        }.width('100%').height('100%')
        if (this.vm.errorType) {
          Column() {
            WikiErrorView({
              errorType: this.vm.errorType,
              retryClickListener: () => { this.vm.errorType = '' },
              backClickListener: () => { this.pathStack.pop() }
            })
          }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
        }
        if (this.vm.loading) {
          Stack({ alignContent: Alignment.TopStart }) {
            Row().width('35%').height(4).backgroundColor(wikiTheme.progressive)
              .position({ x: this.progressOffset + '%', y: 0 })
          }.width('100%').height(4).margin({ top: 64 }).backgroundColor(wikiTheme.border).clip(true)
            .onAppear(() => {
              this.progressOffset = -35
              this.getUIContext().animateTo({ duration: 900, iterations: -1, curve: Curve.Linear }, () => {
                this.progressOffset = 100
              })
            })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.init(ctx.pathInfo.param as ResetParams)
    })
    .onHidden(() => { this.vm.stop() })
  }
}
