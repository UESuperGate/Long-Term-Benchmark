/* Port of page/Page.kt and history/HistoryEntry.kt (r/50600), reduced to what the edit flow reads. */
import { SectionModel } from '../sdk/Sdk';
import { PageTitle } from './PageTitle';

export class Page {
  title: PageTitle;
  revision: number;
  sections: SectionModel[];
  isArticle: boolean;
  descriptionEditable: boolean;

  constructor(title: PageTitle, revision: number, sections: SectionModel[], isArticle: boolean, descriptionEditable: boolean) {
    this.title = title;
    this.revision = revision;
    this.sections = sections;
    this.isArticle = isArticle;
    this.descriptionEditable = descriptionEditable;
  }
}

export class HistoryEntry {
  static readonly SOURCE_INTERNAL_LINK: number = 1;
  static readonly SOURCE_EXTERNAL_LINK: number = 2;
  title: PageTitle;
  source: number;

  constructor(title: PageTitle, source: number) {
    this.title = title;
    this.source = source;
  }
}

export enum TabPosition {
  CURRENT_TAB = 'CURRENT_TAB',
  CURRENT_TAB_SQUASH = 'CURRENT_TAB_SQUASH',
  NEW_TAB_BACKGROUND = 'NEW_TAB_BACKGROUND',
  NEW_TAB_FOREGROUND = 'NEW_TAB_FOREGROUND',
  EXISTING_TAB = 'EXISTING_TAB'
}
