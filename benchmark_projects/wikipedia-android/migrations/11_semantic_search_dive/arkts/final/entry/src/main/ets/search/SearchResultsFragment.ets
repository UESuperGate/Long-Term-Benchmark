import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { ABTest } from '../analytics/ABTest';
import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { WikiSite } from '../dataclient/WikiSite';
import { PageTitle } from '../page/PageTitle';
import { Extras } from '../sdk/Sdk';
import { Prefs } from '../settings/Prefs';
import { FeedbackUtil } from '../util/FeedbackUtil';
import { SearchFragment } from './SearchFragment';
import { SearchResult } from './SearchResult';
import { SearchResultsViewModel } from './SearchResultsViewModel';
import { SemanticSearchAbTest } from './semantic/SemanticSearchAbTest';

export interface SearchResultCallback {
  navigateToTitle(
    item: PageTitle,
    inNewTab: boolean,
    position: number,
    showSemanticSearchFeedback: boolean,
    highlightText: string | null,
    semanticSearchId: string | null
  ): void;
  showSemanticSearchResultsDialog(query: string): void;
  showSemanticSearchInfoDialog(): void;
  onSemanticSearchFeedbackShown(): void;
  onSemanticSearchIdLoaded(searchId: string): void;
}

export class SearchResultsFragment {
  private parentFragment: SearchFragment;
  readonly viewModel: SearchResultsViewModel = new SearchResultsViewModel();
  private readonly semanticSearchAbTest: SemanticSearchAbTest = new SemanticSearchAbTest();
  isShowing: boolean = false;

  constructor(parentFragment: SearchFragment) {
    this.parentFragment = parentFragment;
    this.viewModel.onSearchTermForLogging = (query: string | null) => {
      if (query !== null && query.length > 0) {
        this.semanticSearchAbTest.runIfEligible(() => {
          const inst = this.parentFragment.activity.instrument;
          if (inst !== null) {
            const isFromRecentSearch = this.viewModel.isFromRecentSearch;
            const ctx: Record<string, Object | null> = {};
            ctx['query'] = query;
            ctx['query_trunc'] = query.length > 256;
            inst.submitInteraction(
              'init',
              null,
              isFromRecentSearch ? 'recent_search' : null,
              isFromRecentSearch ? 'search_result' : null,
              null,
              ctx
            );
          }
        });
      }
    };
    this.viewModel.onLexicalResultsForLogging = (data: SearchResult[] | null) => {
      if (data !== null) {
        const inst = this.parentFragment.activity.instrument;
        if (inst !== null) {
          inst.submitInteraction('show_search_result', null, null, null, null,
            this.viewModel.getStandardEventActionContext());
        }
        this.submitSemanticLexicalResultEvent('impression', null);
      }
    };
  }

  isSemanticSearchEffective(): boolean {
    return this.viewModel.isSemanticSearchEnabled && this.viewModel.invokeSource !== InvokeSource.PLACES;
  }

  shouldShowSemanticSearchEntryPoint(): boolean {
    return this.isShowing && this.isSemanticSearchEffective() &&
      this.viewModel.searchTerm !== null && this.viewModel.searchTerm.trim().length > 0 &&
      !this.viewModel.isError;
  }

  shouldShowNoResults(): boolean {
    return !this.viewModel.isLoading && !this.viewModel.isError &&
      this.viewModel.searchTerm !== null && this.viewModel.searchTerm.length > 0 &&
      this.viewModel.lexicalResults.length === 0 && !this.isSemanticSearchEffective();
  }

  show(): void {
    this.isShowing = true;
  }

  hide(): void {
    this.isShowing = false;
  }

  startSearch(term: string | null, force: boolean, isFromRecentSearch: boolean): void {
    if (!force && this.viewModel.searchTerm === term && this.viewModel.languageCode === this.parentFragment.searchLanguageCode) {
      return;
    }
    const inst = this.parentFragment.activity.instrument;
    if (inst !== null) {
      inst.setDefaultMediaWikiData(WikiSite.forLanguageCode(this.parentFragment.searchLanguageCode).dbName());
    }
    this.viewModel.updateLanguageCode(this.parentFragment.searchLanguageCode);
    this.viewModel.updateSearchTerm(term !== null && term.trim().length > 0 ? term : '');
    this.viewModel.isFromRecentSearch = isFromRecentSearch;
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
    this.submitSemanticLexicalResultEvent('click', result);
    this.parentFragment.navigateToTitle(result.pageTitle, false, index, false, null, null);
  }

  clickSemanticSearchEntryCard(): void {
    if (!this.shouldShowSemanticSearchEntryPoint()) {
      return;
    }
    const isFirstUse = this.viewModel.isSemanticSearchFirstUse;
    if (isFirstUse) {
      Prefs.setSemanticSearchFirstUse(false);
    }
    this.semanticSearchAbTest.runIfEligible(() => {
      const inst = this.parentFragment.activity.instrument;
      if (inst !== null) {
        inst.submitInteraction('click', null, null, 'enter_semantic_search');
        if (isFirstUse) {
          inst.submitInteraction('click', null, null, 'try_now_button');
        }
      }
    });
    if (this.viewModel.searchTerm !== null) {
      this.parentFragment.showSemanticSearchResultsDialog(this.viewModel.searchTerm);
    }
  }

  clickSemanticSearchInfo(): void {
    if (!this.shouldShowSemanticSearchEntryPoint()) {
      return;
    }
    this.semanticSearchAbTest.runIfEligible(() => {
      const inst = this.parentFragment.activity.instrument;
      if (inst !== null) {
        inst.submitInteraction('click', null, null, 'info_button');
      }
    });
    this.parentFragment.showSemanticSearchInfoDialog();
  }

  clickSemanticSearchClose(): void {
    if (!this.shouldShowSemanticSearchEntryPoint()) {
      return;
    }
    this.viewModel.disableSemanticSearch();
    this.semanticSearchAbTest.runIfEligible(() => {
      const inst = this.parentFragment.activity.instrument;
      if (inst !== null) {
        inst.submitInteraction('click', null, null, 'close_semantic_button');
      }
    });
    FeedbackUtil.showMessage(
      'semantic_search_snackbar_message',
      'semantic_search_snackbar_action_label',
      () => {
        const extras: Extras = {};
        WikipediaApp.instance().activities.startActivity('SettingsActivity', extras);
      }
    );
  }

  private submitSemanticLexicalResultEvent(action: string, result: SearchResult | null): void {
    this.semanticSearchAbTest.runIfEligible(() => {
      const inst = this.parentFragment.activity.instrument;
      if (inst !== null) {
        const isTreatment = this.semanticSearchAbTest.group() === ABTest.GROUP_2;
        const ctx = isTreatment
          ? this.viewModel.getSemanticEventActionContext(result)
          : this.viewModel.getStandardEventActionContext(result);
        inst.submitInteraction(action, null, 'lexical_result', 'search_result', null, ctx);
      }
    });
  }

  setInvokeSource(invokeSource: InvokeSource): void {
    this.viewModel.invokeSource = invokeSource;
  }

  setSemanticSearchId(searchId: string): void {
    this.viewModel.lastXSearchIdSemantic = searchId;
  }

  isSemanticSearchFeedbackShown(): boolean {
    return this.viewModel.isSemanticSearchFeedbackShown;
  }

  onSemanticSearchFeedbackShown(): void {
    this.viewModel.isSemanticSearchFeedbackShown = true;
  }
}
