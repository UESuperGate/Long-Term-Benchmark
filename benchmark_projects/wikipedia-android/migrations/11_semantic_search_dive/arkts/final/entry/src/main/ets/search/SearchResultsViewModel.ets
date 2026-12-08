import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { Cancellable } from '../sdk/Sdk';
import { PreferenceKeys, Prefs } from '../settings/Prefs';
import { SearchResult } from './SearchResult';
import { LanguageCount, StandardSearchRepository, StandardSearchResults } from './StandardSearchRepository';
import { SemanticSearchAbTest } from './semantic/SemanticSearchAbTest';

export class SearchResultsViewModel {
  private readonly semanticSearchAbTest: SemanticSearchAbTest = new SemanticSearchAbTest();
  private readonly batchSize: number = 10;
  private readonly delayMillis: number = 200;
  readonly countsPerLanguageCode: LanguageCount[] = [];
  isSemanticSearchFeedbackShown: boolean = false;
  isFromRecentSearch: boolean = false;
  invokeSource: InvokeSource = InvokeSource.SEARCH;

  searchTerm: string | null = null;
  languageCode: string = WikipediaApp.instance().languageState.appLanguageCode;
  lexicalResults: SearchResult[] = [];
  isLoading: boolean = false;
  isError: boolean = false;

  private lastXSearchIdPrefix: string = '';
  private lastXSearchIdFullText: string = '';
  lastXSearchIdSemantic: string = '';
  private isSemanticSearchExposureSent: boolean = false;

  isSemanticSearchEnabled: boolean = false;
  isSemanticSearchFirstUse: boolean = true;

  private debounceTask: Cancellable | null = null;
  private searchGeneration: number = 0;
  private prefObserver: Cancellable | null = null;

  onSearchTermForLogging: ((term: string | null) => void) | null = null;
  onLexicalResultsForLogging: ((results: SearchResult[] | null) => void) | null = null;

  constructor() {
    this.isSemanticSearchEnabled = this.semanticSearchAbTest.isSemanticSearchEnabled(this.languageCode);
    this.isSemanticSearchFirstUse = Prefs.isSemanticSearchFirstUse();
    this.prefObserver = Prefs.observeKeys(
      [
        PreferenceKeys.SEMANTIC_SEARCH_ENABLED,
        PreferenceKeys.SEMANTIC_SEARCH_IS_TEST_ACTIVE,
        PreferenceKeys.SEMANTIC_SEARCH_OVERRIDE_LANGUAGE,
        PreferenceKeys.SEMANTIC_SEARCH_FIRST_USE
      ],
      () => {
        this.isSemanticSearchEnabled = this.semanticSearchAbTest.isSemanticSearchEnabled(this.languageCode);
        this.isSemanticSearchFirstUse = Prefs.isSemanticSearchFirstUse();
      }
    );
  }

  updateSearchTerm(term: string | null): void {
    if (this.searchTerm !== term) {
      this.lastXSearchIdSemantic = '';
    }
    this.searchTerm = term;
    this.scheduleSearch();
  }

  updateLanguageCode(code: string): void {
    if (this.languageCode !== code) {
      this.lastXSearchIdSemantic = '';
    }
    this.languageCode = code;
    this.isSemanticSearchEnabled = this.semanticSearchAbTest.isSemanticSearchEnabled(code);
  }

  refreshSearchResults(): void {
    this.scheduleSearch();
  }

  private scheduleSearch(): void {
    if (this.debounceTask !== null) {
      this.debounceTask.cancel();
    }
    this.searchGeneration++;
    const generation = this.searchGeneration;
    const term = this.searchTerm;
    const lang = this.languageCode;
    this.debounceTask = WikipediaApp.instance().mainScheduler.postDelayed(this.delayMillis, () => {
      if (generation !== this.searchGeneration) {
        return;
      }
      if (this.onSearchTermForLogging !== null) {
        this.onSearchTermForLogging(term);
      }
      if (term !== null && term.trim().length > 0) {
        this.maybeSendSemanticSearchExposure(lang);
      }
      if (term === null || term.length === 0 || lang.length === 0) {
        this.isLoading = false;
        this.isError = false;
        this.lexicalResults = [];
        return;
      }
      this.isLoading = true;
      this.isError = false;
      new StandardSearchRepository().search(
        term,
        lang,
        this.invokeSource,
        null,
        this.batchSize,
        true,
        this.countsPerLanguageCode,
        (res: StandardSearchResults | null, error: Error | null) => {
          if (generation !== this.searchGeneration) {
            return;
          }
          this.isLoading = false;
          if (error !== null || res === null) {
            this.isError = true;
            this.lexicalResults = [];
            return;
          }
          this.isError = false;
          this.lastXSearchIdPrefix = res.xSearchIdPrefix !== null ? res.xSearchIdPrefix : '';
          this.lastXSearchIdFullText = res.xSearchIdFullText !== null ? res.xSearchIdFullText : '';
          this.lexicalResults = res.results;
          if (this.onLexicalResultsForLogging !== null) {
            this.onLexicalResultsForLogging(res.results);
          }
        }
      );
    });
  }

  getStandardEventActionContext(result: SearchResult | null = null): Record<string, Object | null> {
    const ctx: Record<string, Object | null> = {};
    ctx['search_id_pre'] = this.lastXSearchIdPrefix;
    ctx['search_id_ful'] = this.lastXSearchIdFullText;
    if (result !== null) {
      ctx['position'] = result.indexInApiCall;
      ctx['type'] = result.type;
    }
    return ctx;
  }

  getSemanticEventActionContext(result: SearchResult | null = null): Record<string, Object | null> {
    const ctx: Record<string, Object | null> = {};
    ctx['search_id_pre'] = this.lastXSearchIdPrefix;
    ctx['search_id_ful'] = this.lastXSearchIdFullText;
    ctx['search_id_sem'] = this.lastXSearchIdSemantic;
    if (result !== null) {
      ctx['position'] = result.indexInApiCall;
      ctx['type'] = result.type;
    }
    return ctx;
  }

  private maybeSendSemanticSearchExposure(languageCode: string): void {
    if (this.isSemanticSearchExposureSent || this.invokeSource === InvokeSource.PLACES ||
      !Prefs.isSemanticSearchEnabled() || !this.semanticSearchAbTest.isSemanticSearchEligible(languageCode)) {
      return;
    }
    this.isSemanticSearchExposureSent = true;
    this.semanticSearchAbTest.maybeSendExposureEvent();
  }

  disableSemanticSearch(): void {
    Prefs.setSemanticSearchEnabled(false);
  }

  cleanup(): void {
    if (this.debounceTask !== null) {
      this.debounceTask.cancel();
    }
    if (this.prefObserver !== null) {
      this.prefObserver.cancel();
    }
  }
}
