import { ComponentContent } from '@kit.ArkUI'
import { DeviceProvisioningPageViewModel } from './viewmodel/DeviceProvisioningPageViewModel'

interface DeviceProvisioningParams {
  isLinkedDevice?: boolean
}

interface DeviceProvisioningDialogActions {
  onContinue: () => void
  onCancel: () => void
}

@Builder
function deviceProvisioningDialog(actions: DeviceProvisioningDialogActions) {
  Column() {
    Text($r('app.string.DeviceProvisioningActivity_link_a_signal_device'))
      .fontSize(24)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.signal_colorOnSurface'))
    Text($r('app.string.DeviceProvisioningActivity_to_link_a_desktop_or_ipad_to_this_signal_account'))
      .fontSize(14)
      .fontColor($r('app.color.signal_colorOnSurface'))
      .margin({ top: 16 })
    Row() {
      Text($r('app.string.LinkDeviceFragment__cancel'))
        .fontSize(14)
        .fontColor($r('app.color.signal_colorPrimary'))
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .onClick(actions.onCancel)
      Text($r('app.string.DeviceProvisioningActivity_continue'))
        .fontSize(14)
        .fontColor($r('app.color.signal_colorPrimary'))
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .onClick(actions.onContinue)
    }
    .width('100%')
    .justifyContent(FlexAlign.End)
    .margin({ top: 24 })
  }
  .width('100%')
  .padding(24)
  .alignItems(HorizontalAlign.Start)
}

@Builder
export function DeviceProvisioningPageBuilder() {
  DeviceProvisioningPage()
}

@ComponentV2
export struct DeviceProvisioningPage {
  @Local vm: DeviceProvisioningPageViewModel = new DeviceProvisioningPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()
  private dialogContent: ComponentContent<Object> | undefined = undefined
  private dialogHandled: boolean = false

  private closeDialog(afterClose: () => void): void {
    if (this.dialogContent === undefined) {
      afterClose()
      return
    }
    const content: ComponentContent<Object> = this.dialogContent
    this.dialogContent = undefined
    this.getUIContext().getPromptAction().closeCustomDialog(content)
      .then(() => {
        content.dispose()
        afterClose()
      })
      .catch(() => {
        content.dispose()
        afterClose()
      })
  }

  private continueToLinkedDevices(): void {
    this.dialogHandled = true
    this.closeDialog(() => {
      // AppSettingsActivity.linkedDevices() starts the settings host and finishes this Activity.
      this.pathStack.replacePathByName('AppSettingsShell', { selected: 'LinkDevicePage' })
    })
  }

  private cancelProvisioning(): void {
    this.dialogHandled = true
    this.closeDialog(() => this.pathStack.pop())
  }

  private showProvisioningDialog(): void {
    if (this.dialogContent !== undefined) {
      return
    }
    this.dialogHandled = false
    const actions: DeviceProvisioningDialogActions = {
      onContinue: () => this.continueToLinkedDevices(),
      onCancel: () => this.cancelProvisioning()
    }
    this.dialogContent = new ComponentContent(this.getUIContext(), wrapBuilder(deviceProvisioningDialog), actions)
    this.getUIContext().getPromptAction().openCustomDialog(this.dialogContent, {
      autoCancel: true,
      onDidDisappear: () => {
        if (!this.dialogHandled) {
          this.dialogHandled = true
          this.dialogContent?.dispose()
          this.dialogContent = undefined
          this.pathStack.pop()
        }
      }
    }).catch(() => {
      this.dialogContent?.dispose()
      this.dialogContent = undefined
      this.pathStack.pop()
    })
  }

  build() {
    NavDestination() {
      Column().width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = ctx.pathInfo.param as DeviceProvisioningParams | undefined
      this.vm.setLinkedDevice(params?.isLinkedDevice ?? false)
      if (this.vm.isLinkedDevice) {
        // DeviceProvisioningActivity.java:25-29 rejects linking from an already linked device.
        this.pathStack.clear()
      } else {
        this.showProvisioningDialog()
      }
    })
  }
}
