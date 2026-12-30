@ObservedV2
export class WatchlistExpiryDialogViewModel {
  @Trace selected: string = 'never'
  @Trace busy: boolean = false

  select(expiry: string): void {
    this.selected = expiry
    this.busy = true
  }

  finish(): void {
    this.busy = false
  }
}
