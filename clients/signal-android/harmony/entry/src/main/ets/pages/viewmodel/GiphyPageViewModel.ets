@ObservedV2
export class GiphyPageViewModel {
  @Trace query: string = '';
  // TODO(data-layer): Bind the Giphy search stream and paging controller.
  @Trace loading: boolean = true;
  @Trace empty: boolean = false;

  updateQuery(value: string): void {
    this.query = value;
  }

  // SETTER-UNUSED: the pending Giphy search data layer will deliver result counts.
  applyResultCount(count: number): void {
    this.loading = false;
    this.empty = count === 0;
  }
}
