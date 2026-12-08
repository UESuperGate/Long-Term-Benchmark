import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { HistoryEntry } from '../page/Page';
import { PageActivity } from '../page/PageActivity';
import { PageTitle } from '../page/PageTitle';
import { Extras } from '../sdk/Sdk';
import { RecentSearchesFragment } from './RecentSearchesFragment';
import { SearchActivity } from './SearchActivity';
import { SearchResultCallback, SearchResultsFragment } from './SearchResultsFragment';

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
    const inst = this.activity.instrument;
    if (inst !== null) {
      inst.submitInteraction('search_impression', this.invokeSource.value);
    }
    if (this.query !== null && this.query.length > 0) {
      this.startSearch(this.query, false);
    }
  }

  onQueryTextChange(queryText: string): void {
    this.startSearch(queryText.trim(), false);
  }

  switchToSearch(text: string): void {
    this.startSearch(text, true);
  }

  onLanguageTabSelected(selectedLanguageCode: string): void {
    this.searchLanguageCode = selectedLanguageCode;
    this.startSearch(this.query, false);
  }

  private startSearch(term: string | null, force: boolean): void {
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
      this.searchResultsFragment.startSearch(term, force);
    }
  }

  navigateToTitle(item: PageTitle, inNewTab: boolean, position: number): void {
    const pageActivity = new PageActivity();
    const historyEntry = new HistoryEntry(item, HistoryEntry.SOURCE_SEARCH);
    const extras: Extras = {};
    extras[PageActivity.ARG_TITLE] = item;
    extras[PageActivity.EXTRA_HISTORYENTRY] = historyEntry;
    WikipediaApp.instance().activities.startHostedActivity(pageActivity, extras);
    pageActivity.startWithIntent(extras);
  }
}
