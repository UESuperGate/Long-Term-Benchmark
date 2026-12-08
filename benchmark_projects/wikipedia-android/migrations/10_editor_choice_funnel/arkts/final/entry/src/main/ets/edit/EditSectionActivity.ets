/*
 * Port of edit/EditSectionActivity.kt (r/50610), reduced to the source editor's funnel: loading the section, the
 * preview and summary steps, saving, waiting for the new revision, failures and leaving the editor. Views are replaced
 * by the `step` they show; edit notices, captchas, temporary-account dialogs, image insertion and the syntax toolbar are
 * not part of the slice.
 */
import { WikipediaApp } from '../WikipediaApp';
import { EditAttemptStepEvent } from '../analytics/eventplatform/EditAttemptStepEvent';
import { WikiSite } from '../dataclient/WikiSite';
import { PageTitle } from '../page/PageTitle';
import { EditResponse, Extras, HostedActivity } from '../sdk/Sdk';
import { FeedbackUtil } from '../util/FeedbackUtil';
import { Failure, Resource, Success } from '../util/Resource';
import { AlertDialog, MaterialAlertDialogBuilder } from '../views/Dialogs';
import { EditSectionViewModel, MwException } from './EditSectionViewModel';

export const RESULT_REFRESH_PAGE: number = 1;

export enum Step { LOADING = 'loading', EDITING = 'editing', PREVIEW = 'preview', SUMMARY = 'summary', SAVING = 'saving', ERROR = 'error' }

export class EditSectionActivity implements HostedActivity {
  static readonly EXTRA_SECTION_ID: string = 'org.wikipedia.edit_section.sectionid';
  static readonly EXTRA_SECTION_ANCHOR: string = 'org.wikipedia.edit_section.anchor';
  static readonly EXTRA_HIGHLIGHT_TEXT: string = 'org.wikipedia.edit_section.highlight';
  static readonly EXTRA_REV_ID: string = 'org.wikipedia.edit_section.revid';
  static readonly EXTRA_TITLE: string = 'org.wikipedia.edit_section.title';
  static readonly EXTRA_INVOKE_SOURCE: string = 'org.wikipedia.edit_section.invokesource';
  static readonly RESULT_CANCELED: number = 0;

  private extras: Extras;
  private wikiSite: WikiSite;
  private vm: EditSectionViewModel | null = null;
  step: Step = Step.LOADING;
  text: string = '';
  private sectionTextModified: boolean = false;

  constructor(extras: Extras, wikiSite: WikiSite) {
    this.extras = extras;
    this.wikiSite = wikiSite;
  }

  activityName(): string {
    return 'EditSectionActivity';
  }

  get viewModel(): EditSectionViewModel {
    if (this.vm === null) {
      throw new Error('EditSectionActivity is not created');
    }
    return this.vm;
  }

  private editPreviewActive(): boolean {
    return this.step === Step.PREVIEW;
  }

  private editSummaryActive(): boolean {
    return this.step === Step.SUMMARY;
  }

  onCreate(savedInstanceState: Extras | null): void {
    this.vm = new EditSectionViewModel(
      new PageTitle(this.extras[EditSectionActivity.EXTRA_TITLE] as string, this.wikiSite),
      this.extras[EditSectionActivity.EXTRA_INVOKE_SOURCE] as string,
      this.extras[EditSectionActivity.EXTRA_SECTION_ID] as number,
      this.extras[EditSectionActivity.EXTRA_SECTION_ANCHOR] as string | null,
      this.extras[EditSectionActivity.EXTRA_HIGHLIGHT_TEXT] as string | null);
    const viewModel = this.vm;

    viewModel.fetchSectionTextState.collect((it: Resource<string | null>) => {
      // Only send the editing start log event if the activity is created for the first time
      if (savedInstanceState === null && it.kind() !== 'loading') {
        EditAttemptStepEvent.logInit(viewModel.pageTitle, EditAttemptStepEvent.INTERFACE_WIKITEXT, viewModel.editCount);
      }
      if (it.kind() === 'loading') {
        this.step = Step.LOADING;
      } else if (it instanceof Success) {
        this.displaySectionText();
        const error = (it as Success<string | null>).data;
        if (error !== null) {
          FeedbackUtil.showMessage(error);
        }
      } else if (it instanceof Failure) {
        EditAttemptStepEvent.logAbort(viewModel.pageTitle, EditAttemptStepEvent.INTERFACE_WIKITEXT, viewModel.editCount);
        this.step = Step.ERROR;
      }
    });

    viewModel.postEditState.collect((it: Resource<EditResponse>) => {
      if (it.kind() === 'loading') {
        this.step = Step.SAVING;
      } else if (it instanceof Success) {
        const data = (it as Success<EditResponse>).data;
        if (data.editSucceeded) {
          viewModel.waitForRevisionUpdate(data.newRevId);
        } else if (data.code !== null) {
          this.onEditFailure(new MwException(data.code, data.info));
        } else {
          this.onEditFailure(new Error('Received unrecognized edit response'));
        }
      } else if (it instanceof Failure) {
        this.onEditFailure((it as Failure<EditResponse>).throwable);
      }
    });

    viewModel.waitForRevisionState.collect((it: Resource<number>) => {
      if (it instanceof Success) {
        this.onEditSuccess((it as Success<number>).data);
      }
    });
  }

  private displaySectionText(): void {
    this.text = this.viewModel.sectionWikitext ?? '';
    this.sectionTextModified = false;
    this.step = Step.EDITING;
  }

  /** The user changed the wikitext in the edit field. */
  onTextChanged(newText: string): void {
    this.text = newText;
    this.sectionTextModified = this.text !== this.viewModel.sectionWikitextOriginal;
  }

  private onEditSuccess(revID: number): void {
    EditAttemptStepEvent.logSaveSuccess(this.viewModel.pageTitle, revID, EditAttemptStepEvent.INTERFACE_WIKITEXT,
      this.viewModel.editCount + 1);
    // TODO: remove the artificial delay and use the new revision ID returned to request the updated version of the page.
    WikipediaApp.instance().mainScheduler.postDelayed(2000, () => {
      // Build intent that includes the section we were editing, so we can scroll to it later
      const data: Extras = {};
      data[EditSectionActivity.EXTRA_SECTION_ID] = this.viewModel.sectionID;
      data[EditSectionActivity.EXTRA_REV_ID] = revID;
      WikipediaApp.instance().activities.finish(this, RESULT_REFRESH_PAGE, data);
    });
  }

  private onEditFailure(caught: Error | MwException): void {
    EditAttemptStepEvent.logSaveFailure(this.viewModel.pageTitle, EditAttemptStepEvent.INTERFACE_WIKITEXT, this.viewModel.editCount);
    this.step = Step.SUMMARY;
    if (caught instanceof MwException) {
      const mw = caught as MwException;
      new MaterialAlertDialogBuilder()
        .setTitle(mw.code)
        .setMessage(mw.info ?? '')
        .setPositiveButton('ok', null)
        .show();
    } else {
      new MaterialAlertDialogBuilder()
        .setTitle('dialog_message_edit_failed')
        .setMessage((caught as Error).message)
        .setPositiveButton('dialog_message_edit_failed_retry', (dialog: AlertDialog) => {
          dialog.dismiss();
          this.doSave();
        })
        .setNegativeButton('dialog_message_edit_failed_cancel', (dialog: AlertDialog) => dialog.dismiss())
        .show();
    }
  }

  private doSave(): void {
    this.viewModel.postEdit(`/* ${this.viewModel.sectionAnchor ?? ''} */ `, this.text);
  }

  /** The "next" action of the toolbar: preview, then the edit summary, then save. */
  clickNextButton(): void {
    if (this.editSummaryActive()) {
      this.doSave();
      EditAttemptStepEvent.logSaveAttempt(this.viewModel.pageTitle, EditAttemptStepEvent.INTERFACE_WIKITEXT, this.viewModel.editCount);
    } else if (this.editPreviewActive()) {
      this.step = Step.SUMMARY;
    } else if (this.step === Step.EDITING) {
      // we must be showing the editing window, so show the Preview.
      this.step = Step.PREVIEW;
      EditAttemptStepEvent.logSaveIntent(this.viewModel.pageTitle, EditAttemptStepEvent.INTERFACE_WIKITEXT, this.viewModel.editCount);
    }
  }

  onBackPressed(): void {
    if (this.step === Step.SAVING) {
      return;
    }
    if (this.editSummaryActive()) {
      this.step = Step.PREVIEW;
      return;
    }
    if (this.editPreviewActive()) {
      this.step = Step.EDITING;
      return;
    }
    if (this.sectionTextModified) {
      this.doExitActionWithConfirmationDialog(() => this.finish());
      return;
    }
    this.finish();
  }

  private finish(): void {
    const data: Extras = {};
    WikipediaApp.instance().activities.finish(this, EditSectionActivity.RESULT_CANCELED, data);
  }

  private doExitActionWithConfirmationDialog(action: () => void): void {
    if (this.sectionTextModified) {
      new MaterialAlertDialogBuilder()
        .setMessage('edit_abandon_confirm')
        .setPositiveButton('edit_abandon_confirm_yes', (dialog: AlertDialog) => {
          EditAttemptStepEvent.logAbort(this.viewModel.pageTitle, EditAttemptStepEvent.INTERFACE_WIKITEXT, this.viewModel.editCount);
          dialog.dismiss();
          action();
        })
        .setNegativeButton('edit_abandon_confirm_no', (dialog: AlertDialog) => dialog.dismiss())
        .show();
    } else {
      action();
    }
  }

  static newIntent(sectionId: number, sectionAnchor: string | null, title: PageTitle, invokeSource: string,
    highlightText: string | null = null): Extras {
    const extras: Extras = {};
    extras[EditSectionActivity.EXTRA_SECTION_ID] = sectionId;
    extras[EditSectionActivity.EXTRA_SECTION_ANCHOR] = sectionAnchor;
    extras[EditSectionActivity.EXTRA_TITLE] = title.prefixedText();
    extras[EditSectionActivity.EXTRA_INVOKE_SOURCE] = invokeSource;
    extras[EditSectionActivity.EXTRA_HIGHLIGHT_TEXT] = highlightText;
    return extras;
  }
}
