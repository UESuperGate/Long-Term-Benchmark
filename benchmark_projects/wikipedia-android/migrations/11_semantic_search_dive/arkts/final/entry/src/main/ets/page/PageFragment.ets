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
  pendingHighlightText: string | null = null;
  sidePanelHandler: SidePanelHandler = new SidePanelHandler();
  executedJsCommands: string[] = [];

  constructor(callback: PageFragmentCallback) {
    this.callback = callback;
  }

  loadPage(title: PageTitle, entry: HistoryEntry, highlightText: string | null = null): void {
    if (this.title !== null && this.title.equals(title)) {
      if (this.page === null) {
        if (highlightText !== null && highlightText.length > 0) {
          this.pendingHighlightText = highlightText;
        }
        return;
      } else {
        this.title.fragment = title.fragment;
        this.pendingHighlightText = highlightText;
        this.jumpToHighlightOrSection(title.fragment, highlightText);
        return;
      }
    }
    this.title = title;
    this.pendingHighlightText = highlightText;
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
        if ((title.fragment !== null && title.fragment.length > 0) ||
          (this.pendingHighlightText !== null && this.pendingHighlightText.length > 0)) {
          this.jumpToHighlightOrSection(title.fragment, this.pendingHighlightText);
          this.pendingHighlightText = null;
        }
        this.callback.onPageLoadComplete();
      });
  }

  scrollToSection(sectionAnchor: string): void {
    this.executedJsCommands.push(JavaScriptActionHandler.clearHighlight());
    this.executedJsCommands.push(JavaScriptActionHandler.prepareToScrollTo(sectionAnchor, false));
  }

  private jumpToHighlightOrSection(sectionAnchor: string | null, highlightText: string | null): void {
    if (highlightText !== null && highlightText.length > 0) {
      this.executedJsCommands.push(JavaScriptActionHandler.jumpToHighlightOrSection(sectionAnchor, highlightText));
    } else if (sectionAnchor !== null && sectionAnchor.length > 0) {
      this.scrollToSection(sectionAnchor);
    }
  }
}
