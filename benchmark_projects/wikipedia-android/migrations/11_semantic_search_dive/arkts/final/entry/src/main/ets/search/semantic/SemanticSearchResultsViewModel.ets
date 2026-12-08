import { InvokeSource } from '../../Constants';
import { WikipediaApp } from '../../WikipediaApp';
import { WikiSite } from '../../dataclient/WikiSite';
import { AttributionResponse, Cancellable, SearchApiResponse, Task } from '../../sdk/Sdk';
import { UiState } from '../../util/UiState';
import { SearchResult } from '../SearchResult';

export class FeedbackState {
  readonly isVisible: boolean;
  readonly isPositive: boolean | null;

  constructor(isVisible: boolean = false, isPositive: boolean | null = null) {
    this.isVisible = isVisible;
    this.isPositive = isPositive;
  }

  withVisible(isVisible: boolean): FeedbackState {
    return new FeedbackState(isVisible, this.isPositive);
  }

  withPositive(isPositive: boolean | null): FeedbackState {
    return new FeedbackState(this.isVisible, isPositive);
  }
}

export class SemanticSearchResultsViewModel {
  private static readonly FEEDBACK_DISPLAY_DELAY_MILLIS: number = 3000;
  private readonly semanticBatchSize: number = 8;

  readonly searchQuery: string;
  readonly languageCode: string;
  readonly invokeSource: InvokeSource;
  private readonly showFeedback: boolean;

  semanticSearchResultsState: UiState<SearchResult[]> = UiState.loading<SearchResult[]>();
  feedbackState: FeedbackState = new FeedbackState();
  lastXSearchIdSemantic: string = '';
  isFeedbackPending: boolean = false;

  onStateChanged: ((state: UiState<SearchResult[]>) => void) | null = null;
  onFeedbackVisible: Task | null = null;
  private feedbackTimer: Cancellable | null = null;

  constructor(searchQuery: string, languageCodeArg: string, invokeSource: InvokeSource, showFeedback: boolean) {
    this.searchQuery = searchQuery;
    this.languageCode = languageCodeArg.length > 0
      ? languageCodeArg
      : WikipediaApp.instance().languageState.appLanguageCode;
    this.invokeSource = invokeSource;
    this.showFeedback = showFeedback;
    this.loadSemanticSearchResults();
  }

  selectFeedbackRating(isPositive: boolean): void {
    this.feedbackState = this.feedbackState.withPositive(isPositive);
  }

  submitFeedback(): void {
    this.feedbackState = this.feedbackState.withVisible(false);
  }

  onFeedbackShown(): void {
    this.isFeedbackPending = false;
  }

  suppressFeedback(): void {
    this.isFeedbackPending = false;
    this.cancelTimers();
    this.feedbackState = this.feedbackState.withVisible(false);
  }

  deferFeedbackToArticle(): boolean {
    if (!this.feedbackState.isVisible) {
      return false;
    }
    this.feedbackState = this.feedbackState.withVisible(false);
    return true;
  }

  cancelTimers(): void {
    if (this.feedbackTimer !== null) {
      this.feedbackTimer.cancel();
      this.feedbackTimer = null;
    }
  }

  loadSemanticSearchResults(): void {
    this.cancelTimers();
    this.semanticSearchResultsState = UiState.loading<SearchResult[]>();
    if (this.onStateChanged !== null) {
      this.onStateChanged(this.semanticSearchResultsState);
    }
    if (this.searchQuery.length === 0 || this.languageCode.length === 0) {
      this.semanticSearchResultsState = UiState.success<SearchResult[]>([]);
      if (this.onStateChanged !== null) {
        this.onStateChanged(this.semanticSearchResultsState);
      }
      return;
    }
    const wikiSite = WikiSite.forLanguageCode(this.languageCode);
    WikipediaApp.instance().service.fullTextSearch(
      this.languageCode,
      this.searchQuery,
      this.semanticBatchSize,
      0,
      'hl',
      (response: SearchApiResponse | null, error: Error | null) => {
        if (error !== null || response === null) {
          this.semanticSearchResultsState = UiState.error<SearchResult[]>(error !== null ? error : new Error('semantic search failed'));
          if (this.onStateChanged !== null) {
            this.onStateChanged(this.semanticSearchResultsState);
          }
          return;
        }
        this.lastXSearchIdSemantic = response.xSearchId !== null ? response.xSearchId : '';
        const sorted = response.pages.slice().sort((a, b) => a.index - b.index);
        const semanticResults: SearchResult[] = [];
        for (let i = 0; i < sorted.length; i++) {
          const p = sorted[i];
          semanticResults.push(SearchResult.fromPage(p, wikiSite, SearchResult.TYPE_SEMANTIC, p.index));
        }
        this.semanticSearchResultsState = UiState.success<SearchResult[]>(semanticResults);
        if (this.onStateChanged !== null) {
          this.onStateChanged(this.semanticSearchResultsState);
        }
        for (let i = 0; i < semanticResults.length; i++) {
          this.loadAttribution(wikiSite, semanticResults[i]);
        }
        this.initFeedbackState(semanticResults);
      }
    );
  }

  private initFeedbackState(semanticResults: SearchResult[]): void {
    if (this.showFeedback && semanticResults.length > 0) {
      this.isFeedbackPending = true;
      this.feedbackTimer = WikipediaApp.instance().mainScheduler.postDelayed(
        SemanticSearchResultsViewModel.FEEDBACK_DISPLAY_DELAY_MILLIS,
        () => {
          if (!this.isFeedbackPending) {
            return;
          }
          this.feedbackState = this.feedbackState.withVisible(true);
          if (this.onFeedbackVisible !== null) {
            this.onFeedbackVisible();
          }
        }
      );
    }
  }

  private loadAttribution(wikiSite: WikiSite, searchResult: SearchResult): void {
    WikipediaApp.instance().service.getAttribution(
      wikiSite.languageCode,
      searchResult.pageTitle.prefixedText(),
      (attr: AttributionResponse | null, error: Error | null) => {
        if (error !== null || attr === null) {
          return;
        }
        if (this.semanticSearchResultsState.kind !== UiState.KIND_SUCCESS || this.semanticSearchResultsState.data === null) {
          return;
        }
        const updated: SearchResult[] = [];
        const current = this.semanticSearchResultsState.data;
        for (let i = 0; i < current.length; i++) {
          const item = current[i];
          if (item.pageTitle.equals(searchResult.pageTitle)) {
            updated.push(item.withAttribution(attr.totalUnique, attr.referenceCount, attr.lastUpdated));
          } else {
            updated.push(item);
          }
        }
        this.semanticSearchResultsState = UiState.success<SearchResult[]>(updated);
      }
    );
  }

  static getQuotationMark(languageCode: string): string {
    if (languageCode === 'ja') {
      return '『';
    }
    if (languageCode === 'ar') {
      return '❞';
    }
    if (languageCode === 'fr') {
      return '«';
    }
    return '«';
  }
}
