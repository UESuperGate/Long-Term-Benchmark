@ObservedV2
export class MediaOverviewPageViewModel {
  @Trace tab: number = 0
  @Trace sorting: number = 0
  @Trace detail: boolean = false
  // TODO(data-layer): replace empty media state with thread media and recipient data.
  @Trace hasMedia: boolean = false
}
