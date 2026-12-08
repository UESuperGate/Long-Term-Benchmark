import { WikipediaApp } from '../WikipediaApp';
import { Cancellable, Extras, Funnel, HostedActivity } from '../sdk/Sdk';
import {
  SemanticSearchArticleFeedbackViewModel, SemanticSearchFeedback
} from '../search/semantic/SemanticSearchArticleFeedbackViewModel';
import { FeedbackSuppression, SemanticSearchFeedbackDialog } from '../search/semantic/SemanticSearchFeedbackDialog';
import { ExclusiveBottomSheetPresenter } from './ExclusiveBottomSheetPresenter';
import { HistoryEntry } from './Page';
import { PageFragment, PageFragmentCallback } from './PageFragment';
import { PageTitle } from './PageTitle';

export class PageActivity implements HostedActivity, PageFragmentCallback {
  static readonly ARG_TITLE: string = 'title';
  static readonly EXTRA_HISTORYENTRY: string = 'org.wikipedia.history.historyentry';
  static readonly EXTRA_SHOW_SEMANTIC_SEARCH_FEEDBACK: string = 'org.wikipedia.search.semantic.show_feedback';
  static readonly EXTRA_SEMANTIC_SEARCH_ID: string = 'org.wikipedia.search.semantic.search_id';
  static readonly EXTRA_SEMANTIC_SEARCH_FUNNEL: string = 'org.wikipedia.search.semantic.funnel';
  static readonly EXTRA_HIGHLIGHT_TEXT: string = 'org.wikipedia.page.highlight_text';

  private resumed: boolean = false;
  private finishing: boolean = false;
  private changingConfigs: boolean = false;
  isCabOpen: boolean = false;
  readonly pageFragment: PageFragment;
  private semanticSearchFeedbackViewModel: SemanticSearchArticleFeedbackViewModel = new SemanticSearchArticleFeedbackViewModel();
  private semanticSearchFeedbackTask: Cancellable | null = null;

  constructor() {
    this.pageFragment = new PageFragment(this);
  }

  activityName(): string {
    return 'PageActivity';
  }

  isResumed(): boolean {
    return this.resumed;
  }

  isFinishing(): boolean {
    return this.finishing;
  }

  isChangingConfigurations(): boolean {
    return this.changingConfigs;
  }

  startWithIntent(extras: Extras): void {
    const rawTitle = extras[PageActivity.ARG_TITLE];
    if (!(rawTitle instanceof PageTitle)) {
      return;
    }
    const title = rawTitle as PageTitle;
    const rawEntry = extras[PageActivity.EXTRA_HISTORYENTRY];
    const entry = rawEntry instanceof HistoryEntry
      ? rawEntry as HistoryEntry
      : new HistoryEntry(title, HistoryEntry.SOURCE_SEARCH);
    this.cancelSemanticSearchFeedback(FeedbackSuppression.LEFT_ARTICLE);
    if (extras[PageActivity.EXTRA_SHOW_SEMANTIC_SEARCH_FEEDBACK] === true) {
      const rawSearchId = extras[PageActivity.EXTRA_SEMANTIC_SEARCH_ID];
      const searchId = typeof rawSearchId === 'string' ? rawSearchId : null;
      const rawFunnel = extras[PageActivity.EXTRA_SEMANTIC_SEARCH_FUNNEL];
      const funnel = rawFunnel instanceof Funnel ? rawFunnel as Funnel : null;
      this.semanticSearchFeedbackViewModel.setup(title, searchId, funnel);
    }
    const rawHighlight = extras[PageActivity.EXTRA_HIGHLIGHT_TEXT];
    const highlightText = typeof rawHighlight === 'string' ? rawHighlight : null;
    this.loadPage(title, entry, highlightText);
  }

  loadPage(title: PageTitle, entry: HistoryEntry, highlightText: string | null = null): void {
    this.pageFragment.loadPage(title, entry, highlightText);
    if (this.pageFragment.page !== null && !this.pageFragment.isLoading) {
      this.scheduleSemanticSearchFeedback();
    }
  }

  onPageLoadComplete(): void {
    this.scheduleSemanticSearchFeedback();
  }

  onPageLoadError(title: PageTitle): void {
    this.cancelSemanticSearchFeedback(null);
  }

  private scheduleSemanticSearchFeedback(): void {
    const pendingFeedback = this.semanticSearchFeedbackViewModel.semanticSearchFeedback;
    if (pendingFeedback === null) {
      return;
    }
    if (this.pageFragment.title === null || !this.pageFragment.title.equals(pendingFeedback.title)) {
      this.cancelSemanticSearchFeedback(FeedbackSuppression.LEFT_ARTICLE);
      return;
    }
    if (this.semanticSearchFeedbackTask !== null) {
      return;
    }
    const delayMillis = this.semanticSearchFeedbackViewModel.startCountdown();
    this.semanticSearchFeedbackTask = WikipediaApp.instance().mainScheduler.postDelayed(delayMillis, () => {
      let suppression: string | null = null;
      if (this.pageFragment.title === null || !this.pageFragment.title.equals(pendingFeedback.title)) {
        suppression = FeedbackSuppression.LEFT_ARTICLE;
      } else if (!this.resumed || ExclusiveBottomSheetPresenter.getCurrentBottomSheet(this) !== null) {
        suppression = FeedbackSuppression.SCREEN_COVERED;
      } else if (this.isCabOpen || this.pageFragment.sidePanelHandler.isVisible) {
        suppression = FeedbackSuppression.STARTED_ACTIVITY;
      }
      if (suppression === null) {
        ExclusiveBottomSheetPresenter.show(
          SemanticSearchFeedbackDialog.newInstance(
            this,
            pendingFeedback.title.wikiSite.languageCode,
            pendingFeedback.searchId,
            pendingFeedback.funnel
          )
        );
      } else {
        this.submitSemanticSearchFeedbackSuppressed(pendingFeedback, suppression);
      }
      this.semanticSearchFeedbackViewModel.clear();
      this.semanticSearchFeedbackTask = null;
    });
  }

  private cancelSemanticSearchFeedback(suppression: string | null): void {
    const pendingFeedback = this.semanticSearchFeedbackViewModel.semanticSearchFeedback;
    if (pendingFeedback !== null && suppression !== null) {
      this.submitSemanticSearchFeedbackSuppressed(pendingFeedback, suppression);
    }
    if (this.semanticSearchFeedbackTask !== null) {
      this.semanticSearchFeedbackTask.cancel();
      this.semanticSearchFeedbackTask = null;
    }
    this.semanticSearchFeedbackViewModel.clear();
  }

  private submitSemanticSearchFeedbackSuppressed(pendingFeedback: SemanticSearchFeedback, suppression: string): void {
    SemanticSearchFeedbackDialog.submitSuppressedEvent(
      SemanticSearchFeedbackDialog.newInstrument(pendingFeedback.funnel, pendingFeedback.title.wikiSite),
      'article_result',
      suppression
    );
  }

  onResume(): void {
    this.resumed = true;
  }

  onPause(): void {
    this.resumed = false;
  }

  onBackPressed(): void {
    this.finishing = true;
    WikipediaApp.instance().activities.finish(this);
  }

  onDestroy(): void {
    if (this.finishing) {
      this.cancelSemanticSearchFeedback(FeedbackSuppression.LEFT_ARTICLE);
    } else if (!this.changingConfigs) {
      this.cancelSemanticSearchFeedback(FeedbackSuppression.SCREEN_COVERED);
    }
  }
}
