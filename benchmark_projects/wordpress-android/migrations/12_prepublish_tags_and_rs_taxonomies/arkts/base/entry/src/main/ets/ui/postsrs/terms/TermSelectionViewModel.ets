import {
  AnyTerm, Cancellable, MainScheduler, NetworkUtilsWrapper, SiteModel, TermEndpointType, TermListParams
} from '../../../sdk/Sdk';
import { PostRsRestClient, TermsPageResult } from '../data/PostRsRestClient';
import { ParentOption, SelectableTerm, TermSelectionEvent, TermSelectionUiState } from './TermSelectionModels';

export class TermSelectionViewModel {
  private static readonly SEARCH_DEBOUNCE_MS: number = 500;
  private static readonly MIN_SEARCH_QUERY_LENGTH: number = 3;

  private isCategories: boolean;
  private initialSelectedIds: number[];
  private site: SiteModel | null;
  private restClient: PostRsRestClient;
  private networkUtilsWrapper: NetworkUtilsWrapper;
  private mainScheduler: MainScheduler;
  private onEvent: (event: TermSelectionEvent) => void;

  readonly endpointType: TermEndpointType;
  uiState: TermSelectionUiState;

  private loadedTerms: AnyTerm[] = [];
  private nextPageParams: TermListParams | null = null;
  private selectedIds: number[] = [];
  private searchJob: Cancellable | null = null;

  constructor(
    isCategories: boolean,
    initialSelectedIds: number[],
    site: SiteModel | null,
    restClient: PostRsRestClient,
    networkUtilsWrapper: NetworkUtilsWrapper,
    mainScheduler: MainScheduler,
    onEvent: (event: TermSelectionEvent) => void,
  ) {
    this.isCategories = isCategories;
    this.initialSelectedIds = initialSelectedIds.slice();
    this.selectedIds = initialSelectedIds.slice();
    this.site = site;
    this.restClient = restClient;
    this.networkUtilsWrapper = networkUtilsWrapper;
    this.mainScheduler = mainScheduler;
    this.onEvent = onEvent;
    this.endpointType = isCategories ? TermEndpointType.CATEGORIES : TermEndpointType.TAGS;
    this.uiState = new TermSelectionUiState(isCategories);

    if (site === null) {
      this.onEvent(TermSelectionEvent.showSnackbar('blog_not_found'));
      this.onEvent(TermSelectionEvent.finish());
    } else {
      this.loadFirstPage();
    }
  }

  get currentSelectedIds(): number[] {
    return this.selectedIds.slice();
  }

  retry(): void {
    this.loadFirstPage();
  }

  onTermToggled(id: number): void {
    const idx = this.selectedIds.indexOf(id);
    if (idx >= 0) {
      this.selectedIds.splice(idx, 1);
    } else {
      this.selectedIds.push(id);
    }
    this.rebuildUi();
  }

  onSearchQueryChanged(query: string): void {
    this.uiState.searchQuery = query;
    if (this.searchJob !== null) {
      this.searchJob.cancel();
      this.searchJob = null;
    }
    const trimmed = query.trim();
    if (trimmed.length > 0 && trimmed.length < TermSelectionViewModel.MIN_SEARCH_QUERY_LENGTH) {
      return;
    }
    this.searchJob = this.mainScheduler.postDelayed(TermSelectionViewModel.SEARCH_DEBOUNCE_MS, (): void => {
      this.uiState.isSearching = true;
      this.loadFirstPage(false);
    });
  }

  onLoadMore(): void {
    if (this.site === null || this.nextPageParams === null) {
      return;
    }
    if (!this.uiState.isLoadingMore) {
      this.uiState.isLoadingMore = true;
      this.fetchPage(this.site, null, this.nextPageParams, true);
    }
  }

  onAddTermClicked(): void {
    const options: ParentOption[] = [];
    if (this.isCategories) {
      for (let i = 0; i < this.loadedTerms.length; i++) {
        options.push(new ParentOption(this.loadedTerms[i].id, this.loadedTerms[i].name));
      }
    }
    this.uiState.showAddDialog = true;
    this.uiState.parentOptions = options;
  }

  onAddDialogDismissed(): void {
    this.uiState.showAddDialog = false;
  }

  onAddTermConfirmed(name: string, parentId: number | null): void {
    if (this.site === null) {
      return;
    }
    this.uiState.showAddDialog = false;
    this.uiState.isCreating = true;
    this.restClient.createTerm(this.site, this.endpointType, name, parentId, (newId: number | null): void => {
      if (newId !== null) {
        if (this.selectedIds.indexOf(newId) < 0) {
          this.selectedIds.push(newId);
        }
        this.loadFirstPage(false);
      } else {
        this.onEvent(TermSelectionEvent.showSnackbar('post_rs_settings_term_create_error'));
        this.uiState.isCreating = false;
      }
    });
  }

  onSaveClicked(): void {
    this.onEvent(TermSelectionEvent.finishWithSelection(this.selectedIds.slice()));
  }

  onBackClicked(): void {
    this.onEvent(TermSelectionEvent.finish());
  }

  private loadFirstPage(showLoading: boolean = true): void {
    if (this.site === null) {
      return;
    }
    if (showLoading) {
      if (!this.networkUtilsWrapper.isNetworkAvailable()) {
        this.uiState = new TermSelectionUiState(this.isCategories);
        this.uiState.isLoading = false;
        this.uiState.error = 'error_generic_network';
        return;
      }
      this.uiState.isLoading = true;
      this.uiState.error = null;
    }
    const trimmed = this.uiState.searchQuery.trim();
    const search = trimmed.length > 0 ? trimmed : null;
    // 27.1 bug: fetches only the first page and does not cancel in-flight loads
    this.fetchPage(this.site, search, null, false);
  }

  private fetchPage(
    site: SiteModel,
    search: string | null,
    params: TermListParams | null,
    append: boolean,
  ): void {
    this.restClient.fetchTermsPage(
      site,
      this.endpointType,
      search,
      params,
      (result: TermsPageResult): void => {
        if (!append) {
          this.loadedTerms = [];
        }
        for (let i = 0; i < result.terms.length; i++) {
          this.loadedTerms.push(result.terms[i]);
        }
        this.nextPageParams = result.nextPageParams;
        this.uiState.isLoading = false;
        this.uiState.isSearching = false;
        this.uiState.isLoadingMore = false;
        this.uiState.isCreating = false;
        this.uiState.canLoadMore = result.nextPageParams !== null;
        this.uiState.error = null;
        this.rebuildUi();
      },
      (): void => {
        if (append) {
          this.uiState.isSearching = false;
          this.uiState.isLoadingMore = false;
          this.onEvent(TermSelectionEvent.showSnackbar('request_failed_message'));
        } else {
          this.uiState.isLoading = false;
          this.uiState.isSearching = false;
          this.uiState.isCreating = false;
          this.uiState.error = 'request_failed_message';
        }
      },
    );
  }

  private rebuildUi(): void {
    const hasSearch = this.uiState.searchQuery.trim().length > 0;
    const terms = (this.isCategories && !hasSearch)
      ? this.sortByHierarchy(this.loadedTerms)
      : this.loadedTerms.slice();
    const byId = new Map<number, AnyTerm>();
    for (let i = 0; i < this.loadedTerms.length; i++) {
      byId.set(this.loadedTerms[i].id, this.loadedTerms[i]);
    }
    const selectable: SelectableTerm[] = [];
    for (let i = 0; i < terms.length; i++) {
      const t = terms[i];
      const level = (this.isCategories && !hasSearch) ? this.getIndentation(byId, t) : 0;
      selectable.push(new SelectableTerm(t.id, t.name, level, this.selectedIds.indexOf(t.id) >= 0));
    }
    this.uiState.terms = selectable;
    this.uiState.hasChanges = !this.setsEqual(this.selectedIds, this.initialSelectedIds);
  }

  private setsEqual(a: number[], b: number[]): boolean {
    const sa = new Set<number>(a);
    const sb = new Set<number>(b);
    if (sa.size !== sb.size) {
      return false;
    }
    let equal = true;
    sa.forEach((v: number): void => {
      if (!sb.has(v)) {
        equal = false;
      }
    });
    return equal;
  }

  private sortByHierarchy(terms: AnyTerm[]): AnyTerm[] {
    const result: AnyTerm[] = [];
    const byId = new Map<number, AnyTerm>();
    for (let i = 0; i < terms.length; i++) {
      byId.set(terms[i].id, terms[i]);
    }
    const visited = new Set<number>();

    const addWithChildren = (term: AnyTerm): void => {
      if (visited.has(term.id)) {
        return;
      }
      visited.add(term.id);
      result.push(term);
      const children: AnyTerm[] = [];
      for (let i = 0; i < terms.length; i++) {
        if (terms[i].parent === term.id) {
          children.push(terms[i]);
        }
      }
      children.sort((x: AnyTerm, y: AnyTerm): number => x.name.toLowerCase().localeCompare(y.name.toLowerCase()));
      for (let i = 0; i < children.length; i++) {
        addWithChildren(children[i]);
      }
    };

    const roots: AnyTerm[] = [];
    for (let i = 0; i < terms.length; i++) {
      const t = terms[i];
      if (t.parent === 0 || t.parent === null || !byId.has(t.parent)) {
        roots.push(t);
      }
    }
    roots.sort((x: AnyTerm, y: AnyTerm): number => x.name.toLowerCase().localeCompare(y.name.toLowerCase()));
    for (let i = 0; i < roots.length; i++) {
      addWithChildren(roots[i]);
    }
    return result;
  }

  private getIndentation(byId: Map<number, AnyTerm>, term: AnyTerm): number {
    let level = 0;
    let parentId = term.parent;
    while (parentId !== null && parentId > 0) {
      const parent = byId.get(parentId);
      if (parent === undefined) {
        break;
      }
      level += 1;
      parentId = parent.parent;
    }
    return level;
  }
}
