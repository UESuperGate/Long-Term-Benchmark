import { AccountInstance } from './AccountInstance';

export class PublicStoriesReportController {
  private readonly account: AccountInstance;
  hiddenStoryIds: Set<string> = new Set<string>();
  submittedReports: string[] = [];

  constructor(account: AccountInstance) {
    this.account = account;
    const raw = this.account.storage.getString('reports', 'hidden_stories');
    if (raw !== null && raw.length > 0) {
      this.hiddenStoryIds = new Set<string>(raw.split(','));
    }
  }

  submitReport(targetId: string, reason: string, confirm: boolean, shouldFail: boolean = false): boolean {
    if (!confirm || shouldFail || reason.trim().length === 0) {
      return false;
    }
    this.submittedReports.push(`${targetId}:${reason}`);
    this.hiddenStoryIds.add(targetId);
    const hidden: string[] = [];
    this.hiddenStoryIds.forEach((id: string) => hidden.push(id));
    this.account.storage.putString('reports', 'hidden_stories', hidden.join(','));
    return true;
  }
}
