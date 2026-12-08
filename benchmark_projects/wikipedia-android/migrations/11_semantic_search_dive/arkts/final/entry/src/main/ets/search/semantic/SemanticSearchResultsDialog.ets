import { InvokeSource } from '../../Constants';
import { ExclusiveBottomSheetPresenter, HostedDialog } from '../../page/ExclusiveBottomSheetPresenter';
import { HostedActivity } from '../../sdk/Sdk';
import { FeedbackUtil } from '../../util/FeedbackUtil';
import { L10nUtil } from '../../util/L10nUtil';
import { StringUtil } from '../../util/StringUtil';
import { UiState } from '../../util/UiState';
import { SearchActivity } from '../SearchActivity';
import { SearchResult } from '../SearchResult';
import { SearchResultCallback } from '../SearchResultsFragment';
import { SemanticSearchAbTest } from './SemanticSearchAbTest';
import { FeedbackSuppression, SemanticSearchFeedbackDialog } from './SemanticSearchFeedbackDialog';
import { SemanticSearchResultsViewModel } from './SemanticSearchResultsViewModel';

export class SemanticSearchResultsDialog implements HostedDialog {
  private readonly hostActivity: HostedActivity | null;
  private readonly callback: SearchResultCallback | null;
  readonly viewModel: SemanticSearchResultsViewModel;
  private lastReportedStatus: string | null = null;

  constructor(
    hostActivity: HostedActivity | null,
    callback: SearchResultCallback | null,
    query: string,
    languageCode: string,
    invokeSource: InvokeSource,
    showFeedback: boolean
  ) {
    this.hostActivity = hostActivity;
    this.callback = callback;
    this.viewModel = new SemanticSearchResultsViewModel(query, languageCode, invokeSource, showFeedback);

    this.viewModel.onStateChanged = (state: UiState<SearchResult[]>) => {
      let status: string = 'loading';
      if (state.kind === UiState.KIND_ERROR) {
        status = 'error';
      } else if (state.kind === UiState.KIND_SUCCESS) {
        status = state.data !== null && state.data.length === 0 ? 'empty' : 'success';
      }
      if (status !== this.lastReportedStatus) {
        this.lastReportedStatus = status;
        if (status === 'success' || status === 'empty') {
          new SemanticSearchAbTest().runIfEligible(() => {
            if (this.hostActivity instanceof SearchActivity) {
              const inst = (this.hostActivity as SearchActivity).instrument;
              if (inst !== null) {
                let ctx: Record<string, Object | null> | null = null;
                if (status === 'success') {
                  ctx = {};
                  ctx['search_id_sem'] = this.viewModel.lastXSearchIdSemantic;
                }
                inst.submitInteraction(
                  'impression',
                  null,
                  status === 'empty' ? 'semantic_result_empty' : 'semantic_result',
                  'search_result',
                  null,
                  ctx
                );
              }
            }
          });
        }
        if (status === 'success' && this.callback !== null) {
          this.callback.onSemanticSearchIdLoaded(this.viewModel.lastXSearchIdSemantic);
        }
      }
    };

    this.viewModel.onFeedbackVisible = () => {
      if (this.viewModel.isFeedbackPending) {
        const resumed = this.hostActivity !== null ? this.hostActivity.isResumed() : false;
        if (resumed) {
          this.viewModel.onFeedbackShown();
          if (this.callback !== null) {
            this.callback.onSemanticSearchFeedbackShown();
          }
        } else {
          this.viewModel.suppressFeedback();
          const inst = this.hostActivity instanceof SearchActivity ? (this.hostActivity as SearchActivity).instrument : null;
          SemanticSearchFeedbackDialog.submitSuppressedEvent(inst, 'cardview_result', FeedbackSuppression.SCREEN_COVERED);
        }
      }
    };
  }

  getHostActivity(): HostedActivity | null {
    return this.hostActivity;
  }

  layoutDirection(): string {
    return L10nUtil.isLangRTL(this.viewModel.languageCode) ? 'rtl' : 'ltr';
  }

  quotationMark(): string {
    return SemanticSearchResultsViewModel.getQuotationMark(this.viewModel.languageCode);
  }

  showLastUpdatedTime(): boolean {
    return this.viewModel.languageCode === 'ar';
  }

  onCreateView(): void {
    if (this.viewModel.onStateChanged !== null) {
      this.viewModel.onStateChanged(this.viewModel.semanticSearchResultsState);
    }
  }

  clickResult(index: number): void {
    const state = this.viewModel.semanticSearchResultsState;
    if (state.kind !== UiState.KIND_SUCCESS || state.data === null) {
      return;
    }
    if (index < 0 || index >= state.data.length) {
      return;
    }
    const searchResult = state.data[index];
    new SemanticSearchAbTest().runIfEligible(() => {
      if (this.hostActivity instanceof SearchActivity) {
        const inst = (this.hostActivity as SearchActivity).instrument;
        if (inst !== null) {
          const ctx: Record<string, Object | null> = {};
          ctx['position'] = searchResult.indexInApiCall;
          ctx['search_id_sem'] = this.viewModel.lastXSearchIdSemantic;
          ctx['type'] = searchResult.type;
          inst.submitInteraction('click', null, 'semantic_result', 'search_result', null, ctx);
        }
      }
    });
    if (this.callback !== null) {
      this.callback.navigateToTitle(
        searchResult.pageTitle,
        false,
        searchResult.indexInApiCall,
        this.viewModel.deferFeedbackToArticle(),
        StringUtil.extractStringFromStyle('searchmatch', searchResult.snippet),
        this.viewModel.lastXSearchIdSemantic
      );
    }
  }

  clickClose(): void {
    new SemanticSearchAbTest().runIfEligible(() => {
      if (this.hostActivity instanceof SearchActivity) {
        const inst = (this.hostActivity as SearchActivity).instrument;
        if (inst !== null) {
          const isFeedbackVisible = this.viewModel.feedbackState.isVisible;
          inst.submitInteraction(
            'click',
            null,
            isFeedbackVisible ? 'cardview_result' : 'semantic_result',
            isFeedbackVisible ? 'close_feedback_button' : 'close_result_button'
          );
        }
      }
    });
    this.dismiss();
  }

  clickRetry(): void {
    this.viewModel.loadSemanticSearchResults();
  }

  selectFeedbackRating(isPositive: boolean): void {
    this.viewModel.selectFeedbackRating(isPositive);
  }

  submitFeedback(feedbackText: string): void {
    const trimmed = feedbackText.trim().substring(0, 230);
    const isPositive = this.viewModel.feedbackState.isPositive;
    this.viewModel.submitFeedback();
    new SemanticSearchAbTest().runIfEligible(() => {
      if (isPositive !== null && this.hostActivity instanceof SearchActivity) {
        const inst = (this.hostActivity as SearchActivity).instrument;
        if (inst !== null) {
          const ctx: Record<string, Object | null> = {};
          ctx['score'] = isPositive ? '1' : '0';
          ctx['text'] = trimmed;
          ctx['search_id_sem'] = this.viewModel.lastXSearchIdSemantic;
          ctx['type'] = SearchResult.TYPE_SEMANTIC;
          inst.submitInteraction('click', null, 'cardview_result', 'feedback_submit', null, ctx);
        }
      }
    });
    FeedbackUtil.showMessage('semantic_search_results_feedback_submitted_message');
  }

  dismiss(): void {
    this.onDestroy();
    ExclusiveBottomSheetPresenter.dismiss(this);
  }

  onDestroy(): void {
    this.viewModel.cancelTimers();
    const changing = this.hostActivity !== null ? this.hostActivity.isChangingConfigurations() : false;
    if (this.viewModel.isFeedbackPending && !changing) {
      this.viewModel.suppressFeedback();
      const inst = this.hostActivity instanceof SearchActivity ? (this.hostActivity as SearchActivity).instrument : null;
      SemanticSearchFeedbackDialog.submitSuppressedEvent(inst, 'cardview_result', FeedbackSuppression.LEFT_ARTICLE);
    }
  }

  static newInstance(
    hostActivity: HostedActivity | null,
    callback: SearchResultCallback | null,
    query: string,
    languageCode: string,
    invokeSource: InvokeSource,
    showFeedback: boolean
  ): SemanticSearchResultsDialog {
    return new SemanticSearchResultsDialog(hostActivity, callback, query, languageCode, invokeSource, showFeedback);
  }
}
