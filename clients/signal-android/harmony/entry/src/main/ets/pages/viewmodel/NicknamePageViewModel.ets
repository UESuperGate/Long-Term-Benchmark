@ObservedV2
export class NicknamePageViewModel {
  @Trace firstName: string = '';
  @Trace lastName: string = '';
  @Trace note: string = '';
  @Trace isEditing: boolean = false;

  setEditing(value: boolean): void {
    this.isEditing = value;
  }

  // TODO(data-layer): load recipient nickname and persist changes.
  canSave(): boolean {
    return this.firstName.trim().length > 0 || this.lastName.trim().length > 0 || this.note.trim().length > 0;
  }
}
