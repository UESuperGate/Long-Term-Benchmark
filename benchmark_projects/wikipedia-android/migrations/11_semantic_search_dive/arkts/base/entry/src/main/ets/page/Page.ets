import { PageTitle } from './PageTitle';

export class HistoryEntry {
  static readonly SOURCE_SEARCH: number = 1;
  static readonly SOURCE_INTERNAL_LINK: number = 2;

  readonly title: PageTitle;
  readonly source: number;

  constructor(title: PageTitle, source: number) {
    this.title = title;
    this.source = source;
  }
}

export class Page {
  readonly title: PageTitle;
  readonly revision: number;
  readonly isArticle: boolean;

  constructor(title: PageTitle, revision: number, isArticle: boolean) {
    this.title = title;
    this.revision = revision;
    this.isArticle = isArticle;
  }
}
