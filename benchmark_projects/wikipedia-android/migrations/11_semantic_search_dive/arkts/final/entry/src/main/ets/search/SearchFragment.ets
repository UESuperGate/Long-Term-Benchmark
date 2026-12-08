import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { ExclusiveBottomSheetPresenter } from '../page/ExclusiveBottomSheetPresenter';
import { HistoryEntry } from '../page/Page';
import { PageActivity } from '../page/PageActivity';
import { PageTitle } from '../page/PageTitle';
import { Extras } from '../sdk/Sdk';
import { RecentSearchesFragment } from './RecentSearchesFragment';
import { SearchActivity } from './SearchActivity';
import { SearchResultCallback, SearchResultsFragment } from './SearchResultsFragment';
import { SemanticSearchAbTest } from './semantic/SemanticSearchAbTest';
import { SemanticSearchInfoDialog } from './semantic/SemanticSearchInfoDialog';
import { SemanticSearchResultsDialog } from './semantic/SemanticSearchResultsDialog';

export class SearchFragment implements SearchResultCallback {
  readonly activity: SearchActivity;
  readonly invokeSource: InvokeSource;
  private query: string | null;
  searchLanguageCode: string = WikipediaApp.instance().languageState.appLanguageCode;

  readonly recentSearchesFragment: RecentSearchesFragment;
  readonly searchResultsFragment: SearchResultsFragment;

  constructor(activity: SearchActivity, invokeSource: InvokeSource, query: string | null = null) {
    this.activity = activity;
    this.invokeSource = invokeSource;
    this.query = query;
    this.recentSearchesFragment = new RecentSearchesFragment(this);
    this.searchResultsFragment = new SearchResultsFragment(this);
  }

  onCreateView(): void {
    this.searchResultsFragment.setInvokeSource(this.invokeSource);
    new SemanticSearchAbTest().runIfEligible(() => {
      const inst = this.activity.instrument;
      if (inst !== null) {
        inst.submitInteraction('impression', null, this.invokeSource.value);
      }
    });
    if (this.query !== null && this.query.length > 0) {
      this.startSearch(this.query, false, false);
    }
  }

  onQueryTextChange(queryText: string): void {
    this.startSearch(queryText.trim(), false, false);
  }

  switchToSearch(text: string): void {
    this.startSearch(text, true, true);
  }

  onLanguageTabSelected(selectedLanguageCode: string): void {
    this.searchLanguageCode = selectedLanguageCode;
    this.startSearch(this.query, false, false);
  }

  private startSearch(term: string | null, force: boolean, isFromRecentSearch: boolean): void {
    if (term === null || term.length === 0) {
      this.searchResultsFragment.hide();
    } else {
      this.searchResultsFragment.show();
    }
    this.query = term;
    if ((term === null || term.trim().length === 0) && !force) {
      return;
    }
    if (this.searchResultsFragment.isShowing) {
      this.searchResultsFragment.startSearch(term, force, isFromRecentSearch);
    }
  }

  navigateToTitle(
    item: PageTitle,
    inNewTab: boolean,
    position: number,
    showSemanticSearchFeedback: boolean = false,
    highlightText: string | null = null,
    semanticSearchId: string | null = null
  ): void {
    const pageActivity = new PageActivity();
    const historyEntry = new HistoryEntry(item, HistoryEntry.SOURCE_SEARCH);
    const extras: Extras = {};
    extras[PageActivity.ARG_TITLE] = item;
    extras[PageActivity.EXTRA_HISTORYENTRY] = historyEntry;
    extras[PageActivity.EXTRA_SHOW_SEMANTIC_SEARCH_FEEDBACK] = showSemanticSearchFeedback;
    extras[PageActivity.EXTRA_SEMANTIC_SEARCH_ID] = semanticSearchId;
    extras[PageActivity.EXTRA_SEMANTIC_SEARCH_FUNNEL] = this.activity.instrument !== null ? this.activity.instrument.funnel() : null;
    extras[PageActivity.EXTRA_HIGHLIGHT_TEXT] = highlightText;
    WikipediaApp.instance().activities.startHostedActivity(pageActivity, extras);
    pageActivity.startWithIntent(extras);
  }

  showSemanticSearchResultsDialog(query: string): void {
    const dialog = SemanticSearchResultsDialog.newInstance(
      this.activity,
      this,
      query,
      this.searchLanguageCode,
      this.invokeSource,
      !this.searchResultsFragment.isSemanticSearchFeedbackShown()
    );
    ExclusiveBottomSheetPresenter.show(dialog);
    dialog.onCreateView();
  }

  showSemanticSearchInfoDialog(): void {
    const dialog = SemanticSearchInfoDialog.newInstance(this.activity, this.searchLanguageCode);
    ExclusiveBottomSheetPresenter.show(dialog);
    dialog.onCreateView();
  }

  onSemanticSearchFeedbackShown(): void {
    this.searchResultsFragment.onSemanticSearchFeedbackShown();
  }

  onSemanticSearchIdLoaded(searchId: string): void {
    this.searchResultsFragment.setSemanticSearchId(searchId);
  }
}
