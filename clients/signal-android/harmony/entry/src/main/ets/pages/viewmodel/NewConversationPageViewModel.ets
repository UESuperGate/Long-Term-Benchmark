@ObservedV2
export class NewConversationPageViewModel {
  @Trace searchQuery: string = '';

  setSearchQuery(value: string): void {
    this.searchQuery = value;
  }
}
