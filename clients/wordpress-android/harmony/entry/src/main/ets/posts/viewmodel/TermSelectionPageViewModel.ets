import { TaxonomyTreeLoader, TaxonomyTreeRow } from '../service/TaxonomyTreeLoader';

export interface SelectableTermItem {
  id: number;
  name: string;
  level: number;
  selected: boolean;
}

@ObservedV2
export class TermSelectionPageViewModel {
  @Trace isCategories: boolean = true;
  @Trace query: string = '';
  @Trace terms: SelectableTermItem[] = [];
  @Trace selectedIds: number[] = [];
  @Trace initialIds: number[] = [];
  @Trace loading: boolean = false;
  @Trace searching: boolean = false;
  @Trace creating: boolean = false;
  @Trace error: boolean = false;
  @Trace showAdd: boolean = false;
  @Trace name: string = '';
  @Trace parentId: number = 0;
  private localSiteId: number = 0;
  private allTerms: SelectableTermItem[] = [];
  private searchTimer: number = -1;

  initialize(categories: boolean, selected: number[], localSiteId: number): void {
    this.isCategories = categories;
    this.localSiteId = localSiteId;
    this.initialIds = selected.slice();
    this.selectedIds = selected.slice();
    this.loadFromStore();
  }

  async loadFromStore(): Promise<void> {
    this.loading = true;
    this.error = false;
    try {
      const taxonomy = this.isCategories ? 'category' : 'post_tag';
      const tree = await TaxonomyTreeLoader.loadTree(this.localSiteId, taxonomy);
      this.allTerms = tree.map((row: TaxonomyTreeRow): SelectableTermItem => ({
        id: row.id,
        name: row.name,
        level: row.level,
        selected: this.selectedIds.includes(row.id)
      }));
      this.applyFilter();
    } catch (_) {
      this.error = true;
      this.allTerms = [];
      this.terms = [];
    } finally {
      this.loading = false;
    }
  }

  changed(): boolean {
    return this.selectedIds.length !== this.initialIds.length ||
      this.selectedIds.some((id: number) => !this.initialIds.includes(id));
  }

  toggle(id: number): void {
    this.selectedIds = this.selectedIds.includes(id) ?
      this.selectedIds.filter((item: number) => item !== id) : [...this.selectedIds, id];
    this.applyFilter();
  }

  search(query: string): void {
    this.query = query;
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
    }
    this.searchTimer = setTimeout(() => {
      this.searchTimer = -1;
      this.applyFilter();
    }, 500) as number;
  }

  create(): void {
    if (this.name.trim().length === 0) {
      return;
    }
    this.showAdd = false;
    this.name = '';
    this.parentId = 0;
  }

  private applyFilter(): void {
    const needle = this.query.trim().toLowerCase();
    if (needle.length === 0 || needle.length < 3) {
      this.terms = this.allTerms.map((term: SelectableTermItem): SelectableTermItem => ({
        id: term.id,
        name: term.name,
        level: term.level,
        selected: this.selectedIds.includes(term.id)
      }));
      return;
    }
    this.terms = this.allTerms.filter((term: SelectableTermItem) =>
      term.name.toLowerCase().indexOf(needle) >= 0).map((term: SelectableTermItem): SelectableTermItem => ({
      id: term.id,
      name: term.name,
      level: term.level,
      selected: this.selectedIds.includes(term.id)
    }));
  }
}