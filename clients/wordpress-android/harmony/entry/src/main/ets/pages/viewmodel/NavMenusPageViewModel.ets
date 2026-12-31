export interface NavMenusItem {
  id: number;
  title: string;
  description: string;
  url: string;
  type: number;
  parentId: number;
}

@ObservedV2
export class NavMenusPageViewModel {
  @Trace screen: string = 'list';
  @Trace loading: boolean = false;
  @Trace items: NavMenusItem[] = [];
  @Trace itemTitle: string = '';
  @Trace itemDescription: string = '';
  @Trace itemUrl: string = '';
  @Trace itemType: number = 0;
  @Trace itemParent: number = 0;
  @Trace editingId: number = 0;
  @Trace selectedLink: string = '';
  @Trace menus: string[] = ['Primary'];
  @Trace activeMenu: string = 'Primary';
  private localSiteId: number = 0;

  setSiteLocalId(localId: number): void {
    this.localSiteId = localId;
  }

  openNewItem(): void {
    this.itemTitle = ''; this.itemDescription = ''; this.itemUrl = '';
    this.itemType = 0; this.itemParent = 0; this.editingId = 0; this.selectedLink = '';
    this.screen = 'itemDetail';
  }

  editItem(item: NavMenusItem): void {
    this.itemTitle = item.title; this.itemDescription = item.description; this.itemUrl = item.url;
    this.itemType = item.type; this.itemParent = item.parentId; this.editingId = item.id;
    this.screen = 'itemDetail';
  }

  saveItem(): void {
    if (!this.itemTitle.trim()) { return; }
    if (this.itemType === 0 && !this.itemUrl.trim()) { return; }
    if (this.itemType !== 0 && !this.selectedLink && this.editingId === 0) { return; }
    let item: NavMenusItem = { id: this.editingId || Date.now(), title: this.itemTitle,
      description: this.itemDescription, url: this.itemUrl, type: this.itemType, parentId: this.itemParent };
    this.items = this.items.filter((entry: NavMenusItem) => entry.id !== item.id).concat([item]);
    this.screen = 'items';
  }

  deleteItem(): void {
    this.items = this.items.filter((entry: NavMenusItem) => entry.id !== this.editingId);
    this.screen = 'items';
  }

  move(index: number, offset: number): void {
    const target = index + offset;
    if (target < 0 || target >= this.items.length) { return; }
    let next = this.items.slice();
    const item = next[index]; next[index] = next[target]; next[target] = item;
    this.items = next;
  }
}
