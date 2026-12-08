/*
 * Port of edit/EditSectionViewModel.kt (r/50610). Coroutines are replaced by callbacks on the main thread; `delay`
 * uses the MainScheduler leaf. SavedStateHandle extras are passed to the constructor.
 */
import { WikipediaApp } from '../WikipediaApp';
import { PageTitle } from '../page/PageTitle';
import { EditResponse, PageSummaryResponse, SectionTextResponse } from '../sdk/Sdk';
import { Failure, Loading, MutableStateFlow, Resource, Success } from '../util/Resource';

/** A MediaWiki API error returned by the edit request. */
export class MwException {
  code: string;
  info: string | null;

  constructor(code: string, info: string | null) {
    this.code = code;
    this.info = info;
  }
}

export type RevisionCallback = (revision: number | null, error: Error | null) => void;

export class EditSectionViewModel {
  pageTitle: PageTitle;
  invokeSource: string;
  sectionID: number;
  sectionAnchor: string | null;
  textToHighlight: string | null;
  sectionWikitext: string | null = null;
  sectionWikitextOriginal: string | null = null;
  editingAllowed: boolean = false;
  editCount: number = 0;

  // Current revision of the article, to be passed back to the server to detect possible edit conflicts.
  private currentRevision: number = 0;

  fetchSectionTextState: MutableStateFlow<Resource<string | null>> = new MutableStateFlow<Resource<string | null>>(new Resource<string | null>());
  postEditState: MutableStateFlow<Resource<EditResponse>> = new MutableStateFlow<Resource<EditResponse>>(new Resource<EditResponse>());
  waitForRevisionState: MutableStateFlow<Resource<number>> = new MutableStateFlow<Resource<number>>(new Resource<number>());

  constructor(pageTitle: PageTitle, invokeSource: string, sectionID: number, sectionAnchor: string | null,
    textToHighlight: string | null) {
    this.pageTitle = pageTitle;
    this.invokeSource = invokeSource;
    this.sectionID = sectionID;
    this.sectionAnchor = sectionAnchor;
    this.textToHighlight = textToHighlight;
    this.fetchSectionText();
  }

  fetchSectionText(): void {
    this.fetchSectionTextState.value = new Loading<string | null>();
    WikipediaApp.instance().service.getWikiTextForSectionWithInfo(this.pageTitle.prefixedText(),
      this.sectionID >= 0 ? this.sectionID : null, (infoResponse: SectionTextResponse | null, error: Error | null) => {
        if (infoResponse === null) {
          this.fetchSectionTextState.value = new Failure<string | null>(error ?? new Error('unknown error'));
          return;
        }
        this.editCount = infoResponse.userEditCount ?? 0;
        this.pageTitle = new PageTitle(infoResponse.title, this.pageTitle.wikiSite);
        this.sectionWikitext = infoResponse.wikitext;
        this.sectionWikitextOriginal = this.sectionWikitext;
        this.currentRevision = infoResponse.revId;

        const editError = infoResponse.editError;
        if (editError === null) {
          this.editingAllowed = true;
        }
        this.fetchSectionTextState.value = new Success<string | null>(editError);
      });
  }

  postEdit(summaryText: string, editSectionText: string): void {
    this.postEditState.value = new Loading<EditResponse>();
    WikipediaApp.instance().service.postEditSubmit(this.pageTitle.prefixedText(),
      this.sectionID >= 0 ? `${this.sectionID}` : null, summaryText, editSectionText, this.currentRevision,
      (result: EditResponse | null, error: Error | null) => {
        if (result === null) {
          this.postEditState.value = new Failure<EditResponse>(error ?? new Error('unknown error'));
        } else {
          this.postEditState.value = new Success<EditResponse>(result);
        }
      });
  }

  waitForRevisionUpdate(newRevision: number): void {
    EditSectionViewModel.retryUntilNewRevision(this.pageTitle, newRevision, 10, (revision: number | null, error: Error | null) => {
      this.waitForRevisionState.value = new Success<number>(revision !== null ? revision : newRevision);
    });
  }

  /**
   * `suspend fun retryUntilNewRevision(pageTitle, newRevision, maxRetries = 10): Long`. Calls `onDone` with the last
   * revision seen, or with the failure of a summary request.
   */
  static retryUntilNewRevision(pageTitle: PageTitle, newRevision: number, maxRetries: number, onDone: RevisionCallback): void {
    // Implement a retry mechanism to wait for the revision to be available.
    const app = WikipediaApp.instance();
    let retry = 0;
    const attempt = (revision: number): void => {
      if (revision >= newRevision || retry >= maxRetries) {
        onDone(revision, null);
        return;
      }
      app.mainScheduler.postDelayed(2000, () => {
        app.service.getPageSummary(pageTitle.prefixedText(), true, (response: PageSummaryResponse | null, error: Error | null) => {
          if (response === null) {
            onDone(null, error ?? new Error('unknown error'));
            return;
          }
          retry++;
          attempt(response.revision);
        });
      });
    };
    attempt(-1);
  }
}
