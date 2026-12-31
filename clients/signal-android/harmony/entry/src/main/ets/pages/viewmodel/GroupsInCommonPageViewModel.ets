export interface CommonGroup {
  id: string;
  name: string;
}

@ObservedV2
export class GroupsInCommonPageViewModel {
  // TODO(data-layer): Observe named groups shared with the recipient, sorted by display name.
  // STATE-CONST: The repository has not yet been migrated, so the source's initial empty state is preserved.
  @Trace groups: CommonGroup[] = [];
  @Trace recipientId: string = '';
  @Trace openingConversation: boolean = false;

  selectGroup(group: CommonGroup): boolean {
    if (this.openingConversation || !this.groups.some((item: CommonGroup) => item.id === group.id)) {
      return false;
    }
    this.openingConversation = true;
    return true;
  }
}
