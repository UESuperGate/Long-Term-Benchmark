@ObservedV2
export class AddMembersPageViewModel {
  @Trace query: string = '';
  // TODO(data-layer): RecipientPicker populates these with validated recipients.
  @Trace selectedIds: string[] = [];

  setQuery(value: string): void {
    this.query = value;
  }
}
