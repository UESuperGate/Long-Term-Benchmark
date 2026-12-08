import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { Cancellable } from '../sdk/Sdk';
import { SearchResult } from './SearchResult';
import { LanguageCount, StandardSearchRepository, StandardSearchResults } from './StandardSearchRepository';

export class SearchResultsViewModel {
  private readonly batchSize: number = 10;
  private readonly delayMillis: number = 200;
  readonly countsPerLanguageCode: LanguageCount[] = [];
  invokeSource: InvokeSource = InvokeSource.SEARCH;

  searchTerm: string | null = null;
  languageCode: string = WikipediaApp.instance().languageState.appLanguageCode;
  lexicalResults: SearchResult[] = [];
  isLoading: boolean = false;
  isError: boolean = false;

  private lastXSearchIdPrefix: string = '';
  private lastXSearchIdFullText: string = '';
  private debounceTask: Cancellable | null = null;
  private searchGeneration: number = 0;

  onSearchTermForLogging: ((term: string | null) => void) | null = null;
  onLexicalResultsForLogging: ((results: SearchResult[] | null) => void) | null = null;

  updateSearchTerm(term: string | null): void {
    this.searchTerm = term;
    this.scheduleSearch();
  }

  updateLanguageCode(code: string): void {
    this.languageCode = code;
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
}
