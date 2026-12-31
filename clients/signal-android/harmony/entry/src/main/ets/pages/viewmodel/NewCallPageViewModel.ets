@ObservedV2
export class NewCallPageViewModel {
  @Trace searchQuery: string = ''

  refresh(): void {
    // TODO(data-layer): refresh contacts and expose refreshing/error states.
  }
}
