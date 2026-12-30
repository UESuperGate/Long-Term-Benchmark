import { ElementConfirmationDialog } from '../../../components/ConfirmationDialog/ConfirmationDialog'

export type LocalNetworkDialogMode = 'none' | 'rationale' | 'settings'

@ComponentV2
export struct ConfirmationDialog4 {
  @Param mode: LocalNetworkDialogMode = 'none'
  @Param applicationName: string = ''
  @Event onSubmit?: () => void
  @Event onDismiss?: () => void

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private subtitle(): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.screen_local_network_opt_in_subtitle').id, this.applicationName) ?? ''
  }

  build() {
    if (this.mode !== 'none') {
      ElementConfirmationDialog({
        title: this.str($r('app.string.screen_local_network_opt_in_title')),
        content: this.subtitle(),
        submitText: this.str(this.mode === 'rationale' ?
          $r('app.string.dialog_allow_access') : $r('app.string.action_open_settings')),
        cancelText: this.str($r('app.string.action_not_now')),
        onSubmitClick: () => this.onSubmit?.(),
        onDismiss: () => this.onDismiss?.()
      })
    }
  }
}
