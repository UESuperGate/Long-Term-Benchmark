import { WikiSite } from '../dataclient/WikiSite';
import { PageTitle } from '../page/PageTitle';
import { SearchPageModel } from '../sdk/Sdk';

export class SearchResult {
  static readonly TYPE_PREFIX: string = 'PREFIX';
  static readonly TYPE_FULL_TEXT: string = 'FULL_TEXT';
  static readonly TYPE_HISTORY: string = 'HISTORY';
  static readonly TYPE_TAB_LIST: string = 'TAB_LIST';
  static readonly TYPE_READING_LIST: string = 'READING_LIST';
  static readonly TYPE_SEMANTIC: string = 'SEMANTIC';

  readonly pageTitle: PageTitle;
  readonly redirectFrom: string | null;
  readonly type: string;
  readonly snippet: string | null;
  readonly indexInApiCall: number;
  readonly sectionTitle: string | null;
  readonly editCounts: number | null;
  readonly referenceCounts: number | null;
  readonly lastUpdated: string | null;

  constructor(
    pageTitle: PageTitle,
    redirectFrom: string | null = null,
    type: string = SearchResult.TYPE_PREFIX,
    snippet: string | null = null,
    indexInApiCall: number = 0,
    sectionTitle: string | null = null,
    editCounts: number | null = null,
    referenceCounts: number | null = null,
    lastUpdated: string | null = null
  ) {
    this.pageTitle = pageTitle;
    this.redirectFrom = redirectFrom;
    this.type = type;
    this.snippet = snippet;
    this.indexInApiCall = indexInApiCall;
    this.sectionTitle = sectionTitle;
    this.editCounts = editCounts;
    this.referenceCounts = referenceCounts;
    this.lastUpdated = lastUpdated;
  }

  withAttribution(editCounts: number | null, referenceCounts: number | null, lastUpdated: string | null): SearchResult {
    return new SearchResult(
      this.pageTitle,
      this.redirectFrom,
      this.type,
      this.snippet,
      this.indexInApiCall,
      this.sectionTitle,
      editCounts,
      referenceCounts,
      lastUpdated
    );
  }

  static fromPage(
    page: SearchPageModel,
    wiki: WikiSite,
    type: string = SearchResult.TYPE_PREFIX,
    indexInApiCall: number = 0
  ): SearchResult {
    return new SearchResult(
      new PageTitle(page.title, wiki, page.thumbUrl, page.description),
      page.redirectFrom,
      type,
      page.snippet,
      indexInApiCall,
      page.sectionTitle,
      null,
      null,
      null
    );
  }
}
