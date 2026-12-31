import { UnifiedSupportRestService } from '../../connectivity/UnifiedSupportRestService';
import { UnifiedSupportRepository } from '../repository/UnifiedSupportRepository';
import { SelectedSiteStore } from '../../persistence/SelectedSiteStore';

export interface SupportAttachment {
  name: string;
  url: string;
  type: string;
}

export interface SupportDetailMessage {
  id: string;
  author: string;
  text: string;
  timestamp: string;
  isUser: boolean;
  attachments: SupportAttachment[];
}

export interface SupportDetailArgs {
  id?: number;
  title?: string;
  status?: string;
  isBot?: boolean;
  updatedLabel?: string;
  messages?: SupportDetailMessage[];
  canAcceptReply?: boolean;
}

@ObservedV2
export class UnifiedSupportDetailPageViewModel {
  @Trace id: number = 0;
  @Trace title: string = '';
  @Trace status: string = '';
  @Trace isBot: boolean = false;
  @Trace updatedLabel: string = '';
  @Trace messages: SupportDetailMessage[] = [];
  @Trace reply: string = '';
  @Trace includeLogs: boolean = false;
  @Trace replySheet: boolean = false;
  @Trace loading: boolean = false;
  @Trace sending: boolean = false;
  @Trace sendFailed: boolean = false;
  @Trace acceptReply: boolean = true;
  private localBotDraft: boolean = false;

  load(args: SupportDetailArgs): void {
    this.id = args.id ?? 0;
    this.title = args.title ?? '';
    this.status = args.status ?? '';
    this.isBot = args.isBot ?? false;
    this.updatedLabel = args.updatedLabel ?? '';
    this.messages = args.messages ?? [];
    this.acceptReply = args.canAcceptReply ?? (this.status.toLowerCase() !== 'closed');
    this.localBotDraft = this.id <= 0 && this.isBot;
    if (this.id > 0) {
      void this.fetchConversation();
    }
  }

  async fetchConversation(): Promise<void> {
    if (this.id <= 0) {
      return;
    }
    this.loading = true;
    const json = await UnifiedSupportRestService.loadConversation(this.id);
    this.loading = false;
    if (json === undefined) {
      return;
    }
    this.title = json.title ?? this.title;
    this.status = json.status ?? this.status;
    this.isBot = json.is_bot === true || this.isBot;
    this.messages = UnifiedSupportDetailPageViewModel.mapMessages(json);
  }

  private static mapMessages(json: import('../../connectivity/UnifiedSupportRestService').UnifiedConversationJson): SupportDetailMessage[] {
    const rows = json.messages ?? [];
    const mapped: SupportDetailMessage[] = [];
    for (let i = 0; i < rows.length; i++) {
      const row = rows[i];
      const text = row.text ?? row.message ?? '';
      mapped.push({
        id: `${row.id ?? i}`,
        author: row.author ?? '',
        text: text,
        timestamp: row.timestamp ?? row.date ?? '',
        isUser: (row.author_id ?? 0) > 0,
        attachments: []
      });
    }
    return mapped;
  }

  async send(): Promise<void> {
    const text = this.reply.trim();
    if (text.length === 0 || this.sending || this.loading) {
      return;
    }
    this.sending = true;
    this.sendFailed = false;
    let ok = false;
    if (this.localBotDraft) {
      const userId = await SelectedSiteStore.getCurrentUserId();
      const created = await UnifiedSupportRestService.createBotConversation(text, userId);
      ok = created !== undefined;
      if (ok && created !== undefined) {
        this.id = created.id ?? 0;
        this.localBotDraft = false;
        this.messages = UnifiedSupportDetailPageViewModel.mapMessages(created);
        const summary = UnifiedSupportRepository.mapSummary(created);
        this.title = summary.title;
        this.status = summary.status;
      }
    } else if (this.id > 0) {
      const updated = await UnifiedSupportRestService.replyToConversation(this.id, text, []);
      ok = updated !== undefined;
      if (ok && updated !== undefined) {
        this.messages = UnifiedSupportDetailPageViewModel.mapMessages(updated);
      }
    }
    this.sending = false;
    if (!ok) {
      this.sendFailed = true;
      return;
    }
    this.reply = '';
    this.replySheet = false;
  }
}