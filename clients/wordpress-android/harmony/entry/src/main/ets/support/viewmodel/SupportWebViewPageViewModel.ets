import { ZendeskSupportFacade } from '../service/ZendeskSupportFacade';
import { formatChatHistoryForTicket } from '../util/SupportChatHistoryFormatter';

@ObservedV2
export class SupportWebViewPageViewModel {
  @Trace url: string = '';
  @Trace loading: boolean = true;
  @Trace failed: boolean = false;
  @Trace ticketProgress: boolean = false;
  @Trace ticketError: boolean = false;
  @Trace showIdentityDialog: boolean = false;
  @Trace identityEmailSuggestion: string = '';
  @Trace identityNameSuggestion: string = '';
  extraTags: string[] = [];
  private startMessage: string = 'Jetpack Mobile Bot transcript:';
  private questionLabel: string = 'Question:';
  private answerLabel: string = 'Answer:';

  setLocalizedTicketLabels(start: string, question: string, answer: string): void {
    this.startMessage = start;
    this.questionLabel = question;
    this.answerLabel = answer;
  }

  setUrl(url: string): void {
    this.url = url;
  }

  started(): void {
    this.loading = true;
    this.failed = false;
  }

  finished(): void {
    this.loading = false;
  }

  error(): void {
    this.loading = false;
    this.failed = true;
  }

  async onSupportHistoryReceived(historyJson: string, onTicketSuccess: () => void): Promise<void> {
    const startMessage = this.startMessage;
    const questionLabel = this.questionLabel;
    const answerLabel = this.answerLabel;
    if (this.ticketProgress) {
      return;
    }
    const email = await ZendeskSupportFacade.getSupportEmail();
    if (!ZendeskSupportFacade.hasValidSupportEmail(email)) {
      this.identityEmailSuggestion = email;
      this.identityNameSuggestion = '';
      this.showIdentityDialog = true;
      this.pendingHistory = historyJson;
      this.pendingStartMessage = startMessage;
      this.pendingQuestionLabel = questionLabel;
      this.pendingAnswerLabel = answerLabel;
      this.pendingSuccess = onTicketSuccess;
      return;
    }
    await this.submitTicket(historyJson, startMessage, questionLabel, answerLabel, onTicketSuccess);
  }

  private pendingHistory: string = '';
  private pendingStartMessage: string = '';
  private pendingQuestionLabel: string = '';
  private pendingAnswerLabel: string = '';
  private pendingSuccess: () => void = () => {};

  async onIdentityConfirmed(email: string, name: string): Promise<void> {
    this.showIdentityDialog = false;
    await ZendeskSupportFacade.saveSupportIdentity(email, name);
    await this.submitTicket(
      this.pendingHistory,
      this.pendingStartMessage,
      this.pendingQuestionLabel,
      this.pendingAnswerLabel,
      this.pendingSuccess
    );
  }

  onIdentityCancelled(): void {
    this.showIdentityDialog = false;
  }

  private async submitTicket(
    historyJson: string,
    startMessage: string,
    questionLabel: string,
    answerLabel: string,
    onTicketSuccess: () => void
  ): Promise<void> {
    this.ticketProgress = true;
    this.ticketError = false;
    const body = formatChatHistoryForTicket(startMessage, questionLabel, answerLabel, historyJson);
    const err = await ZendeskSupportFacade.submitChatTicket(body, this.extraTags);
    this.ticketProgress = false;
    if (err !== undefined) {
      this.ticketError = true;
      return;
    }
    onTicketSuccess();
  }
}