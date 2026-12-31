export class OldDeviceTransferState {
  private static activeTransfer: boolean = false;

  static hasActiveTransfer(): boolean {
    return OldDeviceTransferState.activeTransfer;
  }

  static setActiveTransfer(active: boolean): void {
    OldDeviceTransferState.activeTransfer = active;
  }

  static clearTransfer(): void {
    OldDeviceTransferState.activeTransfer = false;
  }
}