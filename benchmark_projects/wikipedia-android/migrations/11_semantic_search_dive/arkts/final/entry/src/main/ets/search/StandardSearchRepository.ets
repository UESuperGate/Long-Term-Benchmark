import { InvokeSource } from '../Constants';
import { WikipediaApp } from '../WikipediaApp';
import { WikiSite } from '../dataclient/WikiSite';
import { Callback, SearchApiResponse } from '../sdk/Sdk';
import { SearchResult } from './SearchResult';

export class LanguageCount {
  readonly languageCode: string;
  readonly count: number;

  constructor(languageCode: string, count: number) {
    this.languageCode = languageCode;
    this.count = count;
  }
}

export class StandardSearchResults {
  readonly results: SearchResult[];
  readonly continuation: number | null;
  readonly xSearchIdPrefix: string | null;
  readonly xSearchIdFullText: string | null;

  constructor(
    results: SearchResult[],
    continuation: number | null = null,
    xSearchIdPrefix: string | null = null,
    xSearchIdFullText: string | null = null
  ) {
    this.results = results;
    this.continuation = continuation;
    this.xSearchIdPrefix = xSearchIdPrefix;
    this.xSearchIdFullText = xSearchIdFullText;
  }
}

export class StandardSearchRepository {
  search(
    searchTerm: string,
    languageCode: string,
    invokeSource: InvokeSource,
    continuation: number | null,
    batchSize: number,
    isPrefixSearch: boolean,
    countsPerLanguageCode: LanguageCount[],
    callback: Callback<StandardSearchResults>
  ): void {
    const wikiSite = WikiSite.forLanguageCode(languageCode);
    const resultList: SearchResult[] = [];
    let lastXSearchIdPrefix: string | null = null;
    let lastXSearchIdFullText: string | null = null;
    let currentContinuation: number | null = continuation;

    const dedupe = (items: SearchResult[]): SearchResult[] => {
      const seen = new Set<string>();
      const out: SearchResult[] = [];
      for (let i = 0; i < items.length; i++) {
        const key = items[i].pageTitle.prefixedText();
        if (!seen.has(key)) {
          seen.add(key);
          out.push(items[i]);
        }
      }
      return out;
    };

    const finishCountsIfEmpty = (): void => {
      if (resultList.length === 0 && currentContinuation === null) {
        countsPerLanguageCode.length = 0;
        const langs = WikipediaApp.instance().languageState.appLanguageCodes;
        let idx = 0;
        const nextLang = (): void => {
          if (idx >= langs.length) {
            callback(new StandardSearchResults(dedupe(resultList), currentContinuation, lastXSearchIdPrefix, lastXSearchIdFullText), null);
            return;
          }
          const lang = langs[idx++];
          if (lang === languageCode) {
            countsPerLanguageCode.push(new LanguageCount(lang, 0));
            nextLang();
            return;
          }
          WikipediaApp.instance().service.prefixSearch(lang, searchTerm, batchSize, 0,
            (prefixRes: SearchApiResponse | null, prefixErr: Error | null) => {
              const count = prefixErr === null && prefixRes !== null ? prefixRes.pages.length : 0;
              if (count > 0) {
                countsPerLanguageCode.push(new LanguageCount(lang, count));
                nextLang();
              } else {
                WikipediaApp.instance().service.fullTextSearch(lang, searchTerm, batchSize, null, null,
                  (ftRes: SearchApiResponse | null, ftErr: Error | null) => {
                    const ftCount = ftErr === null && ftRes !== null ? ftRes.pages.length : 0;
                    countsPerLanguageCode.push(new LanguageCount(lang, ftCount));
                    nextLang();
                  });
              }
            });
        };
        nextLang();
      } else {
        callback(new StandardSearchResults(dedupe(resultList), currentContinuation, lastXSearchIdPrefix, lastXSearchIdFullText), null);
      }
    };

    const runFullTextIfNeeded = (): void => {
      if (resultList.length < batchSize) {
        WikipediaApp.instance().service.fullTextSearch(languageCode, searchTerm, batchSize, currentContinuation, null,
          (resp: SearchApiResponse | null, error: Error | null) => {
            if (error !== null || resp === null) {
              callback(null, error !== null ? error : new Error('fullTextSearch failed'));
              return;
            }
            lastXSearchIdFullText = resp.xSearchId;
            currentContinuation = resp.continuationOffset;
            const sorted = resp.pages.slice().sort((a, b) => a.index - b.index);
            for (let i = 0; i < sorted.length; i++) {
              const p = sorted[i];
              resultList.push(SearchResult.fromPage(p, wikiSite, SearchResult.TYPE_FULL_TEXT, p.index));
            }
            finishCountsIfEmpty();
          });
      } else {
        finishCountsIfEmpty();
      }
    };

    if (isPrefixSearch) {
      WikipediaApp.instance().service.prefixSearch(languageCode, searchTerm, batchSize, 0,
        (resp: SearchApiResponse | null, error: Error | null) => {
          if (error !== null || resp === null) {
            callback(null, error !== null ? error : new Error('prefixSearch failed'));
            return;
          }
          lastXSearchIdPrefix = resp.xSearchId;
          currentContinuation = 0;
          const sorted = resp.pages.slice().sort((a, b) => a.index - b.index);
          for (let i = 0; i < sorted.length; i++) {
            const p = sorted[i];
            resultList.push(SearchResult.fromPage(p, wikiSite, SearchResult.TYPE_PREFIX, p.index));
          }
          runFullTextIfNeeded();
        });
    } else {
      runFullTextIfNeeded();
    }
  }
}
