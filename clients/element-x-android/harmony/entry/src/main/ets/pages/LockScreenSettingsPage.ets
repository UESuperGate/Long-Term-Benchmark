import { ElementPreferencePage } from '../components/PreferencePage/PreferencePage'
import { ElementListItem } from '../components/ListItem/ListItem'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { elementTheme } from '../components/ElementTheme'
import { LockScreenSettingsPageViewModel } from './viewmodel/LockScreenSettingsPageViewModel'
import { LockScreenSettingsParams } from './model/LockScreenSettingsPage/LockScreenSettingsState'

@Builder
export function LockScreenSettingsPageBuilder() { LockScreenSettingsPage() }

@ComponentV2
export struct LockScreenSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: LockScreenSettingsPageViewModel = new LockScreenSettingsPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  @Builder
  private changePinText() {
    Text($r('app.string.screen_app_lock_settings_change_pin'))
      .fontSize(17).fontColor($r('app.color.compound_text_primary'))
  }
  @Builder
  private removePinText() {
    Text($r('app.string.screen_app_lock_settings_remove_pin'))
      .fontSize(17).fontColor($r('app.color.compound_text_critical_primary'))
  }
  @Builder
  private content() {
    Column() {
      ElementListItem({ content: () => { this.changePinText() },
        uiOnClick: () => this.pathStack.pushPathByName('SetupPinPage', null) })
      Divider().width('100%')
      if (this.vm.showRemovePinOption) {
        ElementListItem({ content: () => { this.removePinText() },
          uiOnClick: () => this.vm.requestRemovePin() })
      }
      if (this.vm.showToggleBiometric) {
        Divider().width('100%')
        Row() {
          Text($r('app.string.screen_app_lock_settings_enable_biometric_unlock'))
            .fontSize(17).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.vm.isBiometricEnabled })
            .onChange((value: boolean) => {
              if (value === this.vm.isBiometricEnabled) return
              this.vm.toggleBiometric()
            })
        }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16 })
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ElementPreferencePage({ title: this.str($r('app.string.common_screen_lock')),
          onBackClick: () => this.pathStack.pop(), content: () => { this.content() } })
        if (this.vm.showRemovePinConfirmation) {
          ElementConfirmationDialog({
            title: this.str($r('app.string.screen_app_lock_settings_remove_pin_alert_title')),
            content: this.str($r('app.string.screen_app_lock_settings_remove_pin_alert_message')),
            onSubmitClick: () => this.vm.confirmRemovePin(),
            onDismiss: () => this.vm.cancelRemovePin()
          })
        }
        if (this.vm.error) {
          ElementErrorDialog({ title: this.str($r('app.string.dialog_title_error')),
            content: this.str($r('app.string.error_unknown')),
            onSubmit: () => { this.vm.error = false }, onDismiss: () => { this.vm.error = false } })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as LockScreenSettingsParams)
      })
  }
}
