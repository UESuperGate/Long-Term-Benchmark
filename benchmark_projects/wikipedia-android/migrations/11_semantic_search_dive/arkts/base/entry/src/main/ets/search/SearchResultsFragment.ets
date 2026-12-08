import { InvokeSource } from '../Constants';
import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { WikiSite } from '../dataclient/WikiSite';
import { PageTitle } from '../page/PageTitle';
import { SearchFragment } from './SearchFragment';
import { SearchResult } from './SearchResult';
import { SearchResultsViewModel } from './SearchResultsViewModel';

export interface SearchResultCallback {
  navigateToTitle(item: PageTitle, inNewTab: boolean, position: number): void;
}

export class SearchResultsFragment {
  private parentFragment: SearchFragment;
  readonly viewModel: SearchResultsViewModel = new SearchResultsViewModel();
  isShowing: boolean = false;

  constructor(parentFragment: SearchFragment) {
    this.parentFragment = parentFragment;
    this.viewModel.onSearchTermForLogging = (query: string | null) => {
      if (query !== null && query.length > 0) {
        const inst = this.parentFragment.activity.instrument;
        if (inst !== null) {
          const ctx: Record<string, Object | null> = {};
          ctx['query'] = query;
          inst.submitInteraction('search_init', null, null, null, null, ctx);
        }
      }
    };
    this.viewModel.onLexicalResultsForLogging = (data: SearchResult[] | null) => {
      if (data !== null) {
        const inst = this.parentFragment.activity.instrument;
        if (inst !== null) {
          inst.submitInteraction('show_search_result', null, null, null, null,
            this.viewModel.getStandardEventActionContext());
        }
      }
    };
  }

  shouldShowNoResults(): boolean {
    return !this.viewModel.isLoading && !this.viewModel.isError &&
      this.viewModel.searchTerm !== null && this.viewModel.searchTerm.length > 0 &&
      this.viewModel.lexicalResults.length === 0;
  }

  show(): void {
    this.isShowing = true;
  }

  hide(): void {
    this.isShowing = false;
  }

  startSearch(term: string | null, force: boolean): void {
    if (!force && this.viewModel.searchTerm === term && this.viewModel.languageCode === this.parentFragment.searchLanguageCode) {
      return;
    }
    const inst = this.parentFragment.activity.instrument;
    if (inst !== null) {
      inst.setDefaultMediaWikiData(WikiSite.forLanguageCode(this.parentFragment.searchLanguageCode).dbName());
    }
    this.viewModel.updateLanguageCode(this.parentFragment.searchLanguageCode);
    this.viewModel.updateSearchTerm(term !== null && term.trim().length > 0 ? term : '');
    if (force) {
      this.viewModel.refreshSearchResults();
    }
  }

  clickResult(index: number): void {
    if (index < 0 || index >= this.viewModel.lexicalResults.length) {
      return;
    }
    const result = this.viewModel.lexicalResults[index];
    const inst = this.parentFragment.activity.instrument;
    if (inst !== null) {
      inst.submitInteraction(
        'search_result_click',
        null,
        null,
        null,
        TestKitchenAdapter.getPageData(result.pageTitle),
        this.viewModel.getStandardEventActionContext(result)
      );
    }
    this.parentFragment.navigateToTitle(result.pageTitle, false, index);
  }

  setInvokeSource(invokeSource: InvokeSource): void {
    this.viewModel.invokeSource = invokeSource;
  }
}
