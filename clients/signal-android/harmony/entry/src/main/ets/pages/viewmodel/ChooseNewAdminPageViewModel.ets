export interface ChooseNewAdminMember {
  id: string;
  name: string;
}

@ObservedV2
export class ChooseNewAdminPageViewModel {
  // TODO(data-layer): Populate non-admin full members from the group identified by group_id.
  @Trace members: ChooseNewAdminMember[] = [];
  @Trace selectedIds: string[] = [];
  @Trace spinning: boolean = false;

  toggle(id: string): void {
    this.selectedIds = this.selectedIds.includes(id) ?
      this.selectedIds.filter((selected: string) => selected !== id) : [...this.selectedIds, id];
  }
}
