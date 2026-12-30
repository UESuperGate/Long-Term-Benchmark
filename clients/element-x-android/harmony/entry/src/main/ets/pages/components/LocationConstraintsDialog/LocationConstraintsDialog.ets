import { ElementConfirmationDialog } from '../../../components/ConfirmationDialog/ConfirmationDialog'
import { ElementAlertDialog } from '../AlertDialog/AlertDialog'

export type LocationConstraintsState = 'none' | 'permissionRationale' | 'permissionDenied' |
  'serviceDisabled' | 'notEnoughPower'

// features/location/impl/src/main/kotlin/io/element/android/features/location/impl/common/ui/LocationConstraintsDialog.kt:19
@ComponentV2
export struct ElementLocationConstraintsDialog {
  @Param state: LocationConstraintsState = 'none'
  @Param appName: string = ''
  @Event onRequestPermissions: () => void = () => {}
  @Event onOpenAppSettings: () => void = () => {}
  @Event onOpenLocationSettings: () => void = () => {}
  @Event onDismiss: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private withAppName(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id, this.appName) ?? ''
  }

  build() {
    if (this.state === 'permissionRationale') {
      ElementConfirmationDialog({
        content: this.withAppName($r('app.string.error_missing_location_rationale_android')),
        submitText: this.str($r('app.string.action_continue')),
        onSubmitClick: () => this.onRequestPermissions(),
        onDismiss: () => this.onDismiss()
      })
    } else if (this.state === 'permissionDenied') {
      ElementConfirmationDialog({
        content: this.withAppName($r('app.string.error_missing_location_auth_android')),
        submitText: this.str($r('app.string.action_continue')),
        onSubmitClick: () => this.onOpenAppSettings(),
        onDismiss: () => this.onDismiss()
      })
    } else if (this.state === 'serviceDisabled') {
      ElementConfirmationDialog({
        content: this.str($r('app.string.error_location_service_disabled_android')),
        submitText: this.str($r('app.string.action_continue')),
        onSubmitClick: () => this.onOpenLocationSettings(),
        onDismiss: () => this.onDismiss()
      })
    } else if (this.state === 'notEnoughPower') {
      ElementAlertDialog({
        content: this.str($r('app.string.screen_share_location_live_location_missing_permissions')),
        onDismiss: () => this.onDismiss()
      })
    }
  }
}
