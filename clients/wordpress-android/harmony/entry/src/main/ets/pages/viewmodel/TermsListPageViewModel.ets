import { TermRecord } from '../../persistence/model/TermRecord';
import { TermCacheStore } from '../../persistence/TermCacheStore';
import { SelectedSiteRepository } from '../../persistence/SelectedSiteRepository';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { WpNetworkMonitor } from '../../connectivity/WpNetworkMonitor';
import { RemoteTerm, TermsRestService } from '../../connectivity/TermsRestService';
import { TermsSharedState } from './TermsSharedState';

export interface TermsListRawTerm {
  id: number;
  name: string;
  count: number;
  parentId: number;
}

export interface TermsListItem {
  id: number;
  name: string;
  count: number;
  level: number;
}

export interface TermsListParams {
  taxonomy_slug?: string;
  taxonomy_name?: string;
  is_hierarchical?: boolean;
  terms?: TermsListRawTerm[];
  initialState?: string;
}

const SORT_BY_NAME: number = 1;
const SORT_BY_COUNT: number = 2;
const PREF_SORT_BY: string = 'TermsViewModel_SORT_BY';
const PREF_SORT_ORDER: string = 'TermsViewModel_SORT_ORDER';
const SEARCH_DELAY_MS: number = 500;

@ObservedV2
export class TermsListPageViewModel {
  @Trace query: string = '';
  @Trace state: string = 'loading';
  @Trace isRefreshing: boolean = false;
  @Trace sortBy: number = SORT_BY_NAME;
  @Trace ascending: boolean = true;
  @Trace isHierarchical: boolean = false;
  taxonomySlug: string = '';
  taxonomyName: string = '';
  private rawTerms: TermsListRawTerm[] = [];
  private searchTimer: number = -1;

  async start(params: TermsListParams | undefined): Promise<void> {
    this.taxonomySlug = params?.taxonomy_slug ?? '';
    this.taxonomyName = params?.taxonomy_name ?? '';
    this.isHierarchical = params?.is_hierarchical ?? false;
    await this.restorePrefs();
  }

  async load(params: TermsListParams | undefined): Promise<void> {
    await this.start(params);
    if (this.taxonomySlug.length === 0) {
      this.state = 'error';
      return;
    }
    const site = await SelectedSiteRepository.getSelectedSite();
    if (site === undefined) {
      this.state = 'error';
      return;
    }
    const cached = await TermCacheStore.listTerms(site.localId, this.taxonomySlug);
    if (cached.length > 0) {
      this.rawTerms = TermsListPageViewModel.fromRecords(cached);
      this.recomputeState('content');
    }
    const online = await WpNetworkMonitor.isNetworkAvailable();
    if (!online) {
      if (this.rawTerms.length === 0) {
        this.state = 'offline';
      }
      return;
    }
    await this.fetchRemote(false);
  }

  private async restorePrefs(): Promise<void> {
    const sortBy = await appPreferencesStore.getNumber(PREF_SORT_BY, SORT_BY_NAME);
    this.sortBy = sortBy > 0 ? sortBy : SORT_BY_NAME;
    const orderOrdinal = await appPreferencesStore.getNumber(PREF_SORT_ORDER, 0);
    this.ascending = orderOrdinal === 0;
  }

  private async persistSort(): Promise<void> {
    await appPreferencesStore.setNumber(PREF_SORT_BY, this.sortBy);
    await appPreferencesStore.setNumber(PREF_SORT_ORDER, this.ascending ? 0 : 1);
  }

  supportsSortMenu(): boolean {
    return !this.isHierarchical;
  }

  onSearchChange(value: string): void {
    this.query = value;
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
    }
    this.searchTimer = setTimeout(() => {
      this.searchTimer = -1;
      this.fetchRemote(false);
    }, SEARCH_DELAY_MS);
  }

  async setSortByName(): Promise<void> {
    if (this.sortBy === SORT_BY_NAME) {
      return;
    }
    this.sortBy = SORT_BY_NAME;
    await this.persistSort();
    await this.fetchRemote(false);
  }

  async setSortByCount(): Promise<void> {
    if (this.sortBy === SORT_BY_COUNT) {
      return;
    }
    this.sortBy = SORT_BY_COUNT;
    await this.persistSort();
    await this.fetchRemote(false);
  }

  async setAscending(): Promise<void> {
    if (this.ascending) {
      return;
    }
    this.ascending = true;
    await this.persistSort();
    await this.fetchRemote(false);
  }

  async setDescending(): Promise<void> {
    if (!this.ascending) {
      return;
    }
    this.ascending = false;
    await this.persistSort();
    await this.fetchRemote(false);
  }

  async pullToRefresh(): Promise<void> {
    if (this.isRefreshing) {
      return;
    }
    this.isRefreshing = true;
    await this.fetchRemote(true);
    this.isRefreshing = false;
  }

  private async fetchRemote(_isRefresh: boolean): Promise<void> {
    const site = await SelectedSiteRepository.getSelectedSite();
    if (site === undefined) {
      this.state = 'error';
      return;
    }
    if (this.rawTerms.length === 0) {
      this.state = 'loading';
    }
    const search = this.query.trim();
    const orderBy = this.isHierarchical ? undefined : (this.sortBy === SORT_BY_COUNT ? 'count' : 'name');
    const order = this.ascending ? 'asc' : 'desc';
    const result = await TermsRestService.listAll(site, this.taxonomySlug, search, orderBy, order);
    if (!result.complete && this.rawTerms.length === 0) {
      this.state = 'error';
      return;
    }
    if (result.terms.length === 0 && this.rawTerms.length === 0) {
      this.rawTerms = [];
      TermsSharedState.setCurrentTerms([]);
      this.recomputeState(search.length > 0 ? 'emptySearch' : 'empty');
      return;
    }
    if (result.complete && search.length === 0) {
      const records = TermsListPageViewModel.toRecords(site.localId, this.taxonomySlug, result.terms, this.isHierarchical);
      await TermCacheStore.replaceAll(site.localId, this.taxonomySlug, records);
    }
    TermsSharedState.setCurrentTerms(result.terms);
    this.rawTerms = TermsSharedState.toRawTerms(result.terms);
    this.recomputeState('content');
  }

  displayItems(): TermsListItem[] {
    const useHierarchy: boolean = this.isHierarchical && this.query.trim().length === 0;
    let terms: TermsListRawTerm[] = this.rawTerms.slice();
    if (this.query.trim().length > 0) {
      const needle: string = this.query.trim().toLowerCase();
      terms = terms.filter((term: TermsListRawTerm) => term.name.toLowerCase().includes(needle));
    }
    if (useHierarchy) {
      return TermsListPageViewModel.hierarchicalItems(terms);
    }
    terms = TermsListPageViewModel.sortFlat(terms, this.sortBy, this.ascending);
    return terms.map((term: TermsListRawTerm) => {
      const row: TermsListItem = { id: term.id, name: term.name, count: term.count, level: 0 };
      return row;
    });
  }

  private recomputeState(forced: string): void {
    if (forced === 'loading') {
      this.state = 'loading';
      return;
    }
    if (forced === 'offline') {
      this.state = 'offline';
      return;
    }
    if (forced === 'error') {
      this.state = 'error';
      return;
    }
    if (forced === 'empty') {
      this.state = 'empty';
      return;
    }
    const items: TermsListItem[] = this.displayItems();
    if (items.length > 0) {
      this.state = 'content';
    } else if (this.query.trim().length > 0) {
      this.state = 'emptySearch';
    } else {
      this.state = 'empty';
    }
  }

  private static sortFlat(terms: TermsListRawTerm[], sortBy: number, ascending: boolean): TermsListRawTerm[] {
    const sorted: TermsListRawTerm[] = terms.slice();
    sorted.sort((a: TermsListRawTerm, b: TermsListRawTerm) => {
      if (sortBy === SORT_BY_COUNT) {
        if (a.count === b.count) {
          return a.name.localeCompare(b.name);
        }
        return ascending ? a.count - b.count : b.count - a.count;
      }
      return ascending ? a.name.localeCompare(b.name) : b.name.localeCompare(a.name);
    });
    return sorted;
  }

  private static hierarchicalItems(terms: TermsListRawTerm[]): TermsListItem[] {
    const byId: Map<number, TermsListRawTerm> = new Map<number, TermsListRawTerm>();
    terms.forEach((term: TermsListRawTerm) => {
      byId.set(term.id, term);
    });
    const result: TermsListItem[] = [];
    const visited: Set<number> = new Set<number>();

    const appendWithChildren: (term: TermsListRawTerm, level: number) => void = (term: TermsListRawTerm, level: number) => {
      if (visited.has(term.id)) {
        return;
      }
      visited.add(term.id);
      const row: TermsListItem = { id: term.id, name: term.name, count: term.count, level: level };
      result.push(row);
      const children: TermsListRawTerm[] = terms
        .filter((child: TermsListRawTerm) => child.parentId === term.id)
        .sort((a: TermsListRawTerm, b: TermsListRawTerm) => a.name.localeCompare(b.name));
      children.forEach((child: TermsListRawTerm) => {
        appendWithChildren(child, level + 1);
      });
    };

    const roots: TermsListRawTerm[] = terms
      .filter((term: TermsListRawTerm) => term.parentId === 0 || !byId.has(term.parentId))
      .sort((a: TermsListRawTerm, b: TermsListRawTerm) => a.name.localeCompare(b.name));
    roots.forEach((root: TermsListRawTerm) => {
      appendWithChildren(root, 0);
    });
    return result;
  }

  private static fromRecords(records: TermRecord[]): TermsListRawTerm[] {
    const terms: TermsListRawTerm[] = [];
    for (let i = 0; i < records.length; i++) {
      const r = records[i];
      const row: TermsListRawTerm = {
        id: r.remoteId,
        name: r.name,
        count: r.count,
        parentId: r.parent
      };
      terms.push(row);
    }
    return terms;
  }

  private static toRecords(
    localSiteId: number,
    taxonomy: string,
    terms: RemoteTerm[],
    hierarchical: boolean
  ): TermRecord[] {
    const records: TermRecord[] = [];
    for (let i = 0; i < terms.length; i++) {
      const t = terms[i];
      const record: TermRecord = {
        localId: 0,
        localSiteId: localSiteId,
        remoteId: t.id,
        taxonomy: taxonomy,
        name: t.name,
        slug: t.slug,
        description: t.description,
        parent: t.parent,
        hierarchical: hierarchical,
        count: t.count
      };
      records.push(record);
    }
    return records;
  }
}