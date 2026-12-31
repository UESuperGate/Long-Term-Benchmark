export interface PickerMediaItem {
  id: string;
  uri: string;
  title: string;
  kind: string;
}

@ObservedV2
export class MediaPickerPage2ViewModel {
  @Trace selectedIds: string[] = [];

  toggle(id: string, multiple: boolean): void {
    const index = this.selectedIds.indexOf(id);
    if (index >= 0) {
      this.selectedIds = this.selectedIds.filter((value: string) => value !== id);
    } else {
      this.selectedIds = multiple ? [...this.selectedIds, id] : [id];
    }
  }

  position(id: string): number {
    return this.selectedIds.indexOf(id);
  }
}
