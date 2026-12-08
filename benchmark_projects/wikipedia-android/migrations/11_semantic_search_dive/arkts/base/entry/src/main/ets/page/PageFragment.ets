import { WikipediaApp } from '../WikipediaApp';
import { JavaScriptActionHandler } from '../bridge/JavaScriptActionHandler';
import { PageResponse } from '../sdk/Sdk';
import { HistoryEntry, Page } from './Page';
import { PageTitle } from './PageTitle';

export class SidePanelHandler {
  isVisible: boolean = false;
}

export interface PageFragmentCallback {
  onPageLoadComplete(): void;
  onPageLoadError(title: PageTitle): void;
}

export class PageFragment {
  private callback: PageFragmentCallback;
  title: PageTitle | null = null;
  page: Page | null = null;
  isLoading: boolean = false;
  sidePanelHandler: SidePanelHandler = new SidePanelHandler();
  executedJsCommands: string[] = [];

  constructor(callback: PageFragmentCallback) {
    this.callback = callback;
  }

  loadPage(title: PageTitle, entry: HistoryEntry): void {
    if (this.title !== null && this.title.equals(title) && this.page !== null) {
      if (title.fragment !== null && title.fragment.length > 0) {
        this.scrollToSection(title.fragment);
      }
      return;
    }
    this.title = title;
    this.page = null;
    this.isLoading = true;
    WikipediaApp.instance().service.getPage(title.wikiSite.languageCode, title.prefixedText(),
      (response: PageResponse | null, error: Error | null) => {
        this.isLoading = false;
        if (error !== null || response === null) {
          this.callback.onPageLoadError(title);
          return;
        }
        this.page = new Page(title, response.revision, response.isArticle);
        if (title.fragment !== null && title.fragment.length > 0) {
          this.scrollToSection(title.fragment);
        }
        this.callback.onPageLoadComplete();
      });
  }

  scrollToSection(sectionAnchor: string): void {
    this.executedJsCommands.push(JavaScriptActionHandler.prepareToScrollTo(sectionAnchor, false));
  }
}
