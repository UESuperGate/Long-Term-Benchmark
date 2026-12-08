import { PageTitle } from '../../page/PageTitle';
import { Funnel } from '../../sdk/Sdk';
import { SemanticSearchFeedbackDialog } from './SemanticSearchFeedbackDialog';

export class SemanticSearchFeedback {
  readonly title: PageTitle;
  readonly searchId: string | null;
  readonly funnel: Funnel | null;
  readonly dueAtMillis: number | null;

  constructor(title: PageTitle, searchId: string | null, funnel: Funnel | null, dueAtMillis: number | null = null) {
    this.title = title;
    this.searchId = searchId;
    this.funnel = funnel;
    this.dueAtMillis = dueAtMillis;
  }
}

export class SemanticSearchArticleFeedbackViewModel {
  semanticSearchFeedback: SemanticSearchFeedback | null = null;

  setup(title: PageTitle, searchId: string | null, funnel: Funnel | null): void {
    this.semanticSearchFeedback = new SemanticSearchFeedback(title, searchId, funnel, null);
  }

  startCountdown(): number {
    const feedback = this.semanticSearchFeedback;
    if (feedback === null) {
      return 0;
    }
    if (feedback.dueAtMillis === null) {
      this.semanticSearchFeedback = new SemanticSearchFeedback(
        feedback.title,
        feedback.searchId,
        feedback.funnel,
        SemanticSearchFeedbackDialog.ARTICLE_DISPLAY_DELAY_MILLIS
      );
    }
    return SemanticSearchFeedbackDialog.ARTICLE_DISPLAY_DELAY_MILLIS;
  }

  clear(): void {
    this.semanticSearchFeedback = null;
  }
}
