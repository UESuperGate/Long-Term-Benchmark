import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementVisualList } from '../components/VisualList/VisualList'
import { ElementTextField } from '../components/TextField/TextField'
import { ElementPasswordVisibilityToggle } from '../components/PasswordVisibilityToggle/PasswordVisibilityToggle'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementRetryDialog } from '../components/RetryDialog/RetryDialog'
import { elementTheme } from '../components/ElementTheme'
import { DeactivateAccountParams } from './model/DeactivateAccountPage/DeactivateAccountForm'
import { DeactivateAccountPageViewModel } from './viewmodel/DeactivateAccountPageViewModel'

@Builder
export function DeactivateAccountPageBuilder() { DeactivateAccountPage() }

@ComponentV2
export struct DeactivateAccountPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: DeactivateAccountPageViewModel = new DeactivateAccountPageViewModel()
  @Local passwordVisible: boolean = false

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private finish(): void {
    this.pathStack.clear()
    this.pathStack.pushPathByName('OnboardingPage', undefined)
  }
  @Builder
  private backButton() { ElementBackButton({ uiOnClick: () => this.pathStack.pop() }) }
  @Builder
  private passwordToggle() {
    ElementPasswordVisibilityToggle({ visible: this.passwordVisible,
      onToggle: () => { this.passwordVisible = !this.passwordVisible } })
  }
  @Builder
  private content() {
    Scroll() {
      Column({ space: 16 }) {
        Text(this.str($r('app.string.screen_deactivate_account_description'))
          .replace('%1$s', this.str($r('app.string.screen_deactivate_account_description_bold_part')))).fontSize(16)
          .fontColor($r('app.color.compound_text_secondary'))
        ElementVisualList({
          items: [
            { message: this.str($r('app.string.screen_deactivate_account_list_item_1'))
              .replace('%1$s', this.str($r('app.string.screen_deactivate_account_list_item_1_bold_part'))),
              iconVector: $r('app.media.ic_compound_close') },
            { message: $r('app.string.screen_deactivate_account_list_item_2'), iconVector: $r('app.media.ic_compound_close') },
            { message: $r('app.string.screen_deactivate_account_list_item_3'), iconVector: $r('app.media.ic_compound_close') }
          ], uiBackgroundColor: Color.Transparent,
          iconTint: $r('app.color.compound_icon_critical_primary'),
          textColor: $r('app.color.compound_text_secondary')
        })
        ElementVisualList({
          items: [{ message: $r('app.string.screen_deactivate_account_list_item_4'),
            iconVector: $r('app.media.ic_compound_check') }],
          uiBackgroundColor: Color.Transparent,
          iconTint: $r('app.color.compound_icon_success_primary'),
          textColor: $r('app.color.compound_text_secondary')
        })
        Column({ space: 4 }) {
          Row() {
            Text($r('app.string.screen_deactivate_account_delete_all_messages'))
              .fontSize(17).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.vm.form.eraseData })
              .enabled(this.vm.action !== 'loading')
              .onChange((value: boolean) => {
                if (value === this.vm.form.eraseData) return
                this.vm.setEraseData(value)
              })
          }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
          Text($r('app.string.screen_deactivate_account_delete_all_messages_notice'))
            .fontSize(14).fontColor($r('app.color.compound_text_secondary')).padding({ left: 16 })
        }.width('100%').alignItems(HorizontalAlign.Start)
        ElementTextField({ value: this.vm.form.password,
          label: this.str($r('app.string.action_confirm_password')),
          placeholder: this.str($r('app.string.common_password')),
          visualTransformation: this.passwordVisible ? undefined : 'Password',
          readOnly: this.vm.action === 'loading', singleLine: true,
          onValueChange: (value: string) => this.vm.setPassword(value),
          trailingIcon: () => { this.passwordToggle() } })
          .padding({ top: 16 })
        Column().height(32)
        Button($r('app.string.action_delete')).width('100%')
          .backgroundColor($r('app.color.compound_bg_critical_primary'))
          .enabled(this.vm.submitEnabled()).onClick(() => this.vm.requestDeactivate())
      }.width('100%').alignItems(HorizontalAlign.Start)
        .padding({ left: 20, right: 20, top: 16, bottom: 16 })
    }.width('100%').layoutWeight(1).align(Alignment.TopStart)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: this.str($r('app.string.screen_deactivate_account_title')),
            navigationIcon: () => { this.backButton() } })
          this.content()
        }.width('100%').height('100%')
        if (this.vm.action === 'confirming') {
          ElementConfirmationDialog({ title: this.str($r('app.string.screen_deactivate_account_title')),
            content: this.str($r('app.string.screen_deactivate_account_confirmation_dialog_content')),
            submitText: this.str($r('app.string.action_delete')), destructiveSubmit: true,
            onSubmitClick: () => { this.passwordVisible = false; this.vm.confirmDeactivate(() => this.finish()) },
            onDismiss: () => this.vm.closeDialog() })
        }
        if (this.vm.action === 'loading') {
          ElementProgressDialog({ text: this.str($r('app.string.common_please_wait')) })
        }
        if (this.vm.action === 'failure') {
          ElementRetryDialog({ title: this.str($r('app.string.dialog_title_error')),
            content: this.str($r('app.string.error_unknown')),
            onRetry: () => this.vm.retryDeactivate(() => this.finish()), onDismiss: () => this.vm.closeDialog() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as DeactivateAccountParams)
      })
  }
}
