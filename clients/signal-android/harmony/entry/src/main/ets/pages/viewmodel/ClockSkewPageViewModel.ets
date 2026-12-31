@ObservedV2
export class ClockSkewPageViewModel {
  @Trace deviceDateTime: string = ''

  refreshDateTime(): void {
    const now: Date = new Date()
    // TODO(data-layer): match Android's locale-specific short date, time and long time-zone display.
    this.deviceDateTime = now.toLocaleString()
  }
}
