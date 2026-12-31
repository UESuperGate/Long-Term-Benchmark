@ObservedV2
export class CreateGroupPageViewModel {
  @Trace query: string = '';

  setQuery(value: string): void {
    this.query = value;
  }
}
