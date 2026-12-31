@ObservedV2
export class AddToGroupsPageViewModel {
  @Trace query: string = '';
  @Trace multiSelect: boolean = false;
  // Selection remains empty until RecipientPicker is integrated.
  selectedCount: number = 0;

  setQuery(value: string): void {
    this.query = value;
  }
}
