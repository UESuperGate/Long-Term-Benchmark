import { LinkedDevice } from '../model/LinkDevicePage/LinkedDevice'

@ObservedV2
export class LinkDevicePageViewModel {
  @Trace devices: LinkedDevice[] = []
  @Trace deviceListLoading: boolean = false
  @Trace showLearnMoreSheet: boolean = false
  @Trace devicePendingRemoval: LinkedDevice | null = null
  @Trace showFinishedSheet: boolean = false

  atDeviceLimit(): boolean {
    // TODO(data-layer): RemoteConfig.maxLinkedDevices
    return this.devices.length >= 6
  }

  openLearnMore(): void {
    this.showLearnMoreSheet = true
  }

  closeLearnMore(): void {
    this.showLearnMoreSheet = false
  }

  requestRemoveDevice(device: LinkedDevice): void {
    this.devicePendingRemoval = device
  }

  cancelRemoveDevice(): void {
    this.devicePendingRemoval = null
  }

  confirmRemoveDevice(): void {
    if (this.devicePendingRemoval !== null) {
      const id = this.devicePendingRemoval.id
      this.devices = this.devices.filter((d) => d.id !== id)
    }
    this.devicePendingRemoval = null
    // TODO(data-layer): LinkDeviceViewModel.removeDevice
  }

  onLinkNewDevice(atLimit: boolean): void {
    if (atLimit) {
      // TODO(data-layer): snackbar device limit
      return
    }
    // UNWIRED: biometric gate LinkDeviceFragment.kt:241-250
  }
}