/*
 * Port of page/PageFragment.kt and PageFragmentLoadState.kt (r/50610), reduced to page loading, the edit pencils and
 * the edit funnel. The web view's JavaScript bridge is replaced by `onBridgeMessage`.
 */
import { WikipediaApp } from '../WikipediaApp';
import { EditAttemptStepEvent } from '../analytics/eventplatform/EditAttemptStepEvent';
import { EditHandler, EditHandlerFragment } from '../edit/EditHandler';
import { Extras, PageResponse } from '../sdk/Sdk';
import { HistoryEntry, Page } from './Page';
import { PageTitle } from './PageTitle';

export class PageViewModel {
  title: PageTitle | null = null;
  page: Page | null = null;
  curEntry: HistoryEntry | null = null;
}

export interface PageFragmentCallback {
  onPageRequestEditSection(sectionId: number, sectionAnchor: string | null, title: PageTitle, highlightText: string | null): void;
}

export class PageFragment implements EditHandlerFragment {
  model: PageViewModel = new PageViewModel();
  private callback: PageFragmentCallback;
  private editHandler: EditHandler;
  private editCount: number = 0;

  /** CommunicationBridge.isLoading: a page is being loaded. */
  isLoading: boolean = false;
  loadError: string | null = null;

  constructor(callback: PageFragmentCallback) {
    this.callback = callback;
    this.editHandler = new EditHandler(this);
  }

  title(): PageTitle | null {
    return this.model.title;
  }

  page(): Page | null {
    return this.model.page;
  }

  loadPage(title: PageTitle, entry: HistoryEntry, isRefresh: boolean = false): void {
    this.model.title = title;
    this.model.curEntry = entry;
    if (!isRefresh) {
      this.model.page = null;
    }
    this.isLoading = true;
    this.loadError = null;
    WikipediaApp.instance().service.getPage(title.prefixedText(), (response: PageResponse | null, error: Error | null) => {
      if (!title.equals(this.model.title)) {
        return;
      }
      this.isLoading = false;
      if (response === null) {
        this.loadError = error !== null ? error.message : 'error';
        return;
      }
      const page = new Page(new PageTitle(response.title, title.wikiSite), response.revision, response.sections,
        response.isArticle, response.descriptionEditable);
      this.model.page = page;
      this.editHandler.setPage(page);
      const editCount = response.userEditCount ?? 0;
      this.onPageMetadataLoaded(null, editCount);
    });
  }

  onPageMetadataLoaded(redirectedFrom: string | null = null, editCount: number = -1): void {
    this.editCount = editCount;
  }

  refreshPage(): void {
    if (this.isLoading) {
      return;
    }
    const title = this.model.title;
    const entry = this.model.curEntry;
    if (title !== null && entry !== null) {
      this.loadPage(title, entry, true);
    }
  }

  /** A message from the page's JavaScript (`edit_section`, `add_title_description`). */
  onBridgeMessage(messageType: string, payload: Record<string, Object> | null): void {
    this.editHandler.onMessage(messageType, payload);
  }

  onRequestEditSection(sectionId: number, sectionAnchor: string | null, title: PageTitle, highlightText: string | null): void {
    this.callback.onPageRequestEditSection(sectionId, sectionAnchor, title, highlightText);
  }

  /** The "Edit article" item of the page actions. */
  editArticle(): void {
    this.editHandler.startEditingArticle();
  }

  verifyBeforeEditingDescription(text: string | null, invokeSource: string): void {
    const page = this.model.page;
    if (page !== null) {
      const extras: Extras = { 'title': page.title.prefixedText(), 'invokeSource': invokeSource, 'text': text };
      WikipediaApp.instance().activities.startActivity('DescriptionEditActivity', extras);
    }
  }

  dismissEditHandlerMenu(title: PageTitle | null): void {
    if (title !== null) {
      EditAttemptStepEvent.logAbort(title, EditAttemptStepEvent.INTERFACE_WIKITEXT, this.editCount);
    }
  }
}
