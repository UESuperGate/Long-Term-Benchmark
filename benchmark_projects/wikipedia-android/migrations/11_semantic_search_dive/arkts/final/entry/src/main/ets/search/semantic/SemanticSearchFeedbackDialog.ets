import { TestKitchenAdapter } from '../../analytics/testkitchen/TestKitchenAdapter';
import { WikiSite } from '../../dataclient/WikiSite';
import { ExclusiveBottomSheetPresenter, HostedDialog } from '../../page/ExclusiveBottomSheetPresenter';
import { Funnel, HostedActivity, Instrument } from '../../sdk/Sdk';
import { FeedbackUtil } from '../../util/FeedbackUtil';
import { SearchResult } from '../SearchResult';
import { SemanticSearchAbTest } from './SemanticSearchAbTest';
import { SemanticSearchFeedbackViewModel } from './SemanticSearchFeedbackViewModel';

export class FeedbackSuppression {
  static readonly LEFT_ARTICLE: string = 'left_article';
  static readonly STARTED_ACTIVITY: string = 'started_activity';
  static readonly SCREEN_COVERED: string = 'screen_covered';
}

export class SemanticSearchFeedbackDialog implements HostedDialog {
  static readonly ARTICLE_DISPLAY_DELAY_MILLIS: number = 5000;

  private readonly hostActivity: HostedActivity | null;
  readonly viewModel: SemanticSearchFeedbackViewModel;

  constructor(hostActivity: HostedActivity | null, languageCode: string, searchIdSemantic: string | null, funnel: Funnel | null) {
    this.hostActivity = hostActivity;
    this.viewModel = new SemanticSearchFeedbackViewModel(
      languageCode,
      searchIdSemantic !== null ? searchIdSemantic : '',
      funnel
    );
  }

  getHostActivity(): HostedActivity | null {
    return this.hostActivity;
  }

  selectRating(isPositive: boolean): void {
    this.viewModel.selectRating(isPositive);
  }

  clickClose(): void {
    new SemanticSearchAbTest().runIfEligible(() => {
      this.viewModel.instrument.submitInteraction('click', null, 'article_result', 'close_feedback_button');
    });
    this.dismiss();
  }

  clickSubmit(feedbackText: string): void {
    const trimmed = feedbackText.trim().substring(0, 230);
    const isPositive = this.viewModel.selectedRating;
    new SemanticSearchAbTest().runIfEligible(() => {
      if (isPositive !== null) {
        const ctx: Record<string, Object | null> = {};
        ctx['score'] = isPositive ? '1' : '0';
        ctx['text'] = trimmed;
        ctx['search_id_sem'] = this.viewModel.searchIdSemantic;
        ctx['type'] = SearchResult.TYPE_SEMANTIC;
        this.viewModel.instrument.submitInteraction('click', null, 'article_result', 'feedback_submit', null, ctx);
      }
    });
    FeedbackUtil.showMessage('semantic_search_results_feedback_submitted_message');
    this.dismiss();
  }

  dismiss(): void {
    ExclusiveBottomSheetPresenter.dismiss(this);
  }

  static newInstrument(funnel: Funnel | null, wikiSite: WikiSite): Instrument {
    const inst = TestKitchenAdapter.client().getInstrument('apps-search')
      .setDefaultActionSource('search')
      .setDefaultMediaWikiData(wikiSite.dbName())
      .continueFunnel(funnel);
    new SemanticSearchAbTest().setExperimentIfEligible(inst);
    return inst;
  }

  static submitSuppressedEvent(instrument: Instrument | null, actionSubtype: string, suppression: string): void {
    new SemanticSearchAbTest().runIfEligible(() => {
      if (instrument !== null) {
        const ctx: Record<string, Object | null> = {};
        ctx['error_type'] = suppression;
        instrument.submitInteraction('error', null, actionSubtype, 'feedback_prompt', null, ctx);
      }
    });
  }

  static newInstance(
    hostActivity: HostedActivity | null,
    languageCode: string,
    searchIdSemantic: string | null,
    funnel: Funnel | null
  ): SemanticSearchFeedbackDialog {
    return new SemanticSearchFeedbackDialog(hostActivity, languageCode, searchIdSemantic, funnel);
  }
}
