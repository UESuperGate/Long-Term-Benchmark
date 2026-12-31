@ObservedV2
export class DeviceProvisioningPageViewModel {
  // TODO(data-layer): SignalStore.account().isLinkedDevice() is supplied by the account repository.
  @Trace isLinkedDevice: boolean = false

  setLinkedDevice(value: boolean): void {
    this.isLinkedDevice = value
  }
}
