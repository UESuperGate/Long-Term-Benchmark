import { PageTitle } from '../page/PageTitle';

export class HistoryEntry {
  static readonly SOURCE_HISTORY: string = 'HISTORY';
  static readonly SOURCE_READING_LIST: string = 'READING_LIST';
  static readonly SOURCE_FEED_PLACES: string = 'FEED_PLACES';
  static readonly SOURCE_FEED_BASED_ON_INTEREST: string = 'FEED_BASED_ON_INTEREST';
  static readonly SOURCE_FEED_BECAUSE_YOU_READ: string = 'FEED_BECAUSE_YOU_READ';
  static readonly SOURCE_FEED_CONTINUE_READING: string = 'FEED_CONTINUE_READING';

  readonly title: PageTitle;
  readonly source: string;

  constructor(title: PageTitle, source: string) {
    this.title = title;
    this.source = source;
  }
}
