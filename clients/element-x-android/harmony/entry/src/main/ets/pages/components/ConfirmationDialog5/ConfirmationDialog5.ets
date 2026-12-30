import { ElementConfirmationDialog } from '../../../components/ConfirmationDialog/ConfirmationDialog'

// libraries/permissions/api/src/main/kotlin/io/element/android/libraries/permissions/api/PermissionsView.kt:32
@ComponentV2
export struct ElementPermissionSettingsDialog {
  @Param permission: string = 'camera'
  @Param title?: string = undefined
  @Param content?: string = undefined
  @BuilderParam icon?: () => void
  @Event onOpenSystemSettings: () => void = () => {}
  @Event onDismiss: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private permissionContent(): string {
    if (this.permission === 'notification') return this.str($r('app.string.dialog_permission_notification'))
    if (this.permission === 'camera') return this.str($r('app.string.dialog_permission_camera'))
    if (this.permission === 'microphone') return this.str($r('app.string.dialog_permission_microphone'))
    return this.str($r('app.string.dialog_permission_generic'))
  }

  build() {
    ElementConfirmationDialog({
      title: this.title ?? this.str($r('app.string.common_permission')),
      content: this.content ?? this.permissionContent(),
      submitText: this.str($r('app.string.action_open_settings')),
      icon: this.icon,
      onSubmitClick: () => { this.onOpenSystemSettings(); this.onDismiss() },
      onDismiss: () => this.onDismiss()
    })
  }
}
