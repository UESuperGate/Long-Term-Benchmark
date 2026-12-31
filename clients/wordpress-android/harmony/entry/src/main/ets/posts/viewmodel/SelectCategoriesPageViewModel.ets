import { TaxonomyTreeLoader, TaxonomyTreeRow } from '../service/TaxonomyTreeLoader';

export interface SelectCategoriesItem {
  id: number;
  name: string;
  level: number;
}

@ObservedV2
export class SelectCategoriesPageViewModel {
  @Trace items: SelectCategoriesItem[] = [];
  @Trace selected: number[] = [];
  @Trace online: boolean = true;
  @Trace refreshing: boolean = false;
  @Trace showAdd: boolean = false;
  @Trace newName: string = '';
  @Trace parentId: number = 0;
  @Trace nameError: boolean = false;
  private localSiteId: number = 0;

  setContext(localSiteId: number, selectedIds: number[]): void {
    this.localSiteId = localSiteId;
    this.selected = selectedIds.slice();
  }

  async loadFromStore(): Promise<void> {
    this.refreshing = true;
    try {
      const tree = await TaxonomyTreeLoader.loadTree(this.localSiteId, 'category');
      this.items = tree.map((row: TaxonomyTreeRow): SelectCategoriesItem => ({
        id: row.id,
        name: row.name,
        level: row.level
      }));
    } finally {
      this.refreshing = false;
    }
  }

  toggle(id: number): void {
    this.selected = this.selected.includes(id) ? this.selected.filter((item: number) => item !== id) :
      [...this.selected, id];
  }

  beginAdd(): void {
    if (!this.online) {
      return;
    }
    this.newName = '';
    this.parentId = 0;
    this.nameError = false;
    this.showAdd = true;
  }

  submit(): void {
    if (this.newName.replace(/ /g, '').length === 0) {
      this.nameError = true;
      return;
    }
    this.showAdd = false;
  }

  refresh(): void {
    this.loadFromStore();
  }
}