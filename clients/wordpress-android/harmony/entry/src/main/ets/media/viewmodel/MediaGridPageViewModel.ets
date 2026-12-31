export class MediaGridItem {
  id: number = 0;
  name: string = '';
  mime: string = '';
  thumbnail: string = '';
  uploadState: string = '';
  local: boolean = false;
}

@ObservedV2
export class MediaGridPageViewModel {
  @Trace selectedIds: number[] = [];

  selectedPosition(id: number): number {
    return this.selectedIds.indexOf(id);
  }

  toggle(id: number): void {
    const ids = this.selectedIds.slice();
    const index = ids.indexOf(id);
    if (index >= 0) { ids.splice(index, 1); } else { ids.push(id); }
    this.selectedIds = ids;
  }

  visible(items: MediaGridItem[], filter: number, query: string): MediaGridItem[] {
    return items.filter((item: MediaGridItem) => {
      const matchesType = filter === 0 || (filter === 1 && item.mime.startsWith('image/')) ||
        (filter === 2 && item.mime.startsWith('application/')) ||
        (filter === 3 && item.mime.startsWith('video/')) || (filter === 4 && item.mime.startsWith('audio/'));
      return matchesType && item.name.toLowerCase().includes(query.toLowerCase());
    });
  }
}
