@ObservedV2
export class RecipientDisappearingMessagesPageViewModel {
  // TODO(data-layer): load recipient timer or group creation initial value.
  @Trace selectedSeconds: number = 0
  @Trace forResultMode: boolean = false

  select(seconds: number): void {
    this.selectedSeconds = seconds
  }
}
