/**
 * WordPress Android 26.9 Unified Support state machine (`UnifiedSupportViewModel` /
 * `ConversationsSupportViewModel` / `UnifiedSupportRepository`), gated behind
 * `unifiedSupportEnabled` so the 26.8 baseline remains untouched by default.
 */

export const MOBILE_SUPPORT_BOT_ID = 'jetpack-workflow-chat_mobile_support';

export interface SupportConversationRecord {
  id: number;
  type: 'bot' | 'happiness_engineer';
  status: 'bot' | 'open' | 'closed' | string;
  canAcceptReply?: boolean;
  messages?: Array<number | string | { author: string; text: string }>;
}

export interface SupportConversationRow {
  id: number;
  presentation: 'bot' | 'ticket';
  status: string;
}

export interface SupportDetailAffordance {
  id: number;
  composer: 'inline_chat' | 'reply_sheet_button' | 'none';
  typingIndicatorSupported?: boolean;
  closedBanner?: boolean;
}

export interface SupportBotReply {
  conversationId: number;
  botMessageId: number;
  text: string;
}

export interface UnifiedSupportService {
  loadConversations(): Promise<SupportConversationRecord[]>;
  createBotConversation(botId: string, message: string): Promise<SupportBotReply>;
  replyToConversation(conversationId: number, message: string): Promise<Array<number | string>>;
  uploadEncryptedLogs?(): Promise<void>;
  createTempAttachments?(inputs: string[]): Promise<void>;
  removeTempAttachments?(): Promise<void>;
}

export interface UnifiedSupportState {
  unifiedSupportEnabled: boolean;
  surface: 'unified_support' | 'legacy_support';
  entryLabel: 'get_help';
  loading: boolean;
  error: string | null;
  emptyState: boolean;
  rows: SupportConversationRow[];
  selectedConversationId: number;
  selectedConversation: SupportConversationRecord | null;
  selectedMessages: Array<number | string>;
  draft: string;
  attachments: string[];
  includeAppLogs: boolean;
  sheetVisible: boolean;
  sending: boolean;
  effects: Array<Record<string, Object>>;
}

export function renderSupportDetailAffordances(conversations: SupportConversationRecord[]): SupportDetailAffordance[] {
  return conversations.map((c: SupportConversationRecord) => {
    if (c.status === 'bot') {
      return { id: c.id, composer: 'inline_chat', typingIndicatorSupported: true };
    }
    if (c.canAcceptReply !== false && c.status !== 'closed') {
      return { id: c.id, composer: 'reply_sheet_button', closedBanner: false };
    }
    return { id: c.id, composer: 'none', closedBanner: true };
  });
}

export class UnifiedSupportController {
  private loading: boolean = false;
  private error: string | null = null;
  private emptyState: boolean = false;
  private rows: SupportConversationRow[] = [];
  private selectedConversationId: number = 0;
  private selectedConversation: SupportConversationRecord | null = null;
  private selectedMessages: Array<number | string> = [];
  private draft: string = '';
  private attachments: string[] = [];
  private includeAppLogs: boolean = false;
  private sheetVisible: boolean = false;
  private sending: boolean = false;
  private online: boolean = true;
  private effects: Array<Record<string, Object>> = [];

  constructor(
    private unifiedSupportEnabled: boolean = false,
    private service: UnifiedSupportService
  ) {}

  private assertEnabled(): void {
    if (!this.unifiedSupportEnabled) {
      throw new Error('Unified support (26.9+) is disabled in 26.8 baseline profile');
    }
  }

  setOnline(online: boolean): void { this.online = online; }
  setDraft(text: string): void { this.draft = text; }

  seedState(opts: {
    selectedConversationId?: number;
    selectedConversation?: SupportConversationRecord | null;
    selectedMessages?: Array<number | string>;
    draft?: string;
    attachments?: string[];
    includeAppLogs?: boolean;
    sheetVisible?: boolean;
    error?: string | null;
  }): void {
    if (opts.selectedConversationId !== undefined) this.selectedConversationId = opts.selectedConversationId;
    if (opts.selectedConversation !== undefined) this.selectedConversation = opts.selectedConversation;
    if (opts.selectedMessages) this.selectedMessages = opts.selectedMessages.slice();
    if (opts.draft !== undefined) this.draft = opts.draft;
    if (opts.attachments) this.attachments = opts.attachments.slice();
    if (opts.includeAppLogs !== undefined) this.includeAppLogs = opts.includeAppLogs;
    if (opts.sheetVisible !== undefined) this.sheetVisible = opts.sheetVisible;
    if (opts.error !== undefined) this.error = opts.error;
  }

  async openGetHelp(): Promise<UnifiedSupportState> {
    this.assertEnabled();
    this.loading = true;
    this.error = null;
    this.effects.push({ name: 'loadUnifiedConversations' });
    try {
      const records = await this.service.loadConversations();
      this.rows = records.map((r: SupportConversationRecord) => ({
        id: r.id,
        presentation: r.type === 'bot' ? 'bot' : 'ticket',
        status: r.status
      }));
      this.emptyState = this.rows.length === 0;
      this.loading = false;
      return this.state();
    } catch (_) {
      this.loading = false;
      this.error = 'general';
      this.emptyState = false;
      this.rows = [];
      return this.state();
    }
  }

  async retryConversations(): Promise<UnifiedSupportState> {
    return await this.openGetHelp();
  }

  async createBotConversationAndSend(): Promise<UnifiedSupportState> {
    this.assertEnabled();
    if (this.sending) return this.state();
    const submittedText = this.draft;
    this.sending = true;
    this.error = null;
    this.draft = '';
    this.effects.push({ name: 'createBotConversation', botId: MOBILE_SUPPORT_BOT_ID, message: submittedText });
    try {
      const reply = await this.service.createBotConversation(MOBILE_SUPPORT_BOT_ID, submittedText);
      const conv: SupportConversationRecord = {
        id: reply.conversationId,
        type: 'bot',
        status: 'bot',
        canAcceptReply: true,
        messages: [
          { author: 'user', text: submittedText },
          { author: 'bot', text: reply.text }
        ]
      };
      this.selectedConversationId = conv.id;
      this.selectedConversation = conv;
      const botRow: SupportConversationRow = { id: conv.id, presentation: 'bot', status: 'bot' };
      this.rows = [botRow].concat(this.rows.filter((r) => r.id !== conv.id));
      this.sending = false;
      return this.state();
    } catch (_) {
      this.selectedConversationId = 0;
      this.selectedConversation = null;
      this.selectedMessages = [];
      if (!this.draft) this.draft = submittedText;
      this.error = 'general';
      this.sending = false;
      return this.state();
    }
  }

  async sendReply(): Promise<UnifiedSupportState> {
    this.assertEnabled();
    if (this.sending) return this.state();
    if (!this.online) {
      this.error = 'offline';
      return this.state();
    }
    const convId = this.selectedConversationId || (this.selectedConversation ? this.selectedConversation.id : 0);
    const submittedText = this.draft;
    const preSendMessages = this.selectedMessages.slice();
    const hasTemp = this.attachments.length > 0;
    this.sending = true;
    this.error = null;
    this.draft = '';
    this.selectedMessages = preSendMessages.concat(['optimistic']);

    try {
      if (this.includeAppLogs && this.service.uploadEncryptedLogs) {
        this.effects.push({ name: 'uploadEncryptedLogs' });
        await this.service.uploadEncryptedLogs();
      }
      if (hasTemp && this.service.createTempAttachments) {
        this.effects.push({ name: 'createTempAttachments', inputs: this.attachments.slice() });
        await this.service.createTempAttachments(this.attachments.slice());
      }
      this.effects.push({ name: 'replyToUnifiedConversation', conversationId: convId, message: submittedText });
      const updatedMessages = await this.service.replyToConversation(convId, submittedText);
      this.selectedMessages = updatedMessages.slice();
      this.attachments = [];
      this.includeAppLogs = false;
      this.sending = false;
    } catch (_) {
      this.selectedMessages = preSendMessages;
      if (!this.draft) this.draft = submittedText;
      this.error = 'general';
      this.sending = false;
    } finally {
      if (hasTemp && this.service.removeTempAttachments) {
        this.effects.push({ name: 'removeTempAttachments' });
        await this.service.removeTempAttachments();
      }
    }
    return this.state();
  }

  onConversationOpened(conversationId: number): UnifiedSupportState {
    this.assertEnabled();
    if (conversationId !== this.selectedConversationId) {
      this.selectedConversationId = conversationId;
      this.draft = '';
      this.attachments = [];
      this.includeAppLogs = false;
      this.sheetVisible = false;
    }
    return this.state();
  }

  state(): UnifiedSupportState {
    return {
      unifiedSupportEnabled: this.unifiedSupportEnabled,
      surface: this.unifiedSupportEnabled ? 'unified_support' : 'legacy_support',
      entryLabel: 'get_help',
      loading: this.loading,
      error: this.error,
      emptyState: this.emptyState,
      rows: this.rows.slice(),
      selectedConversationId: this.selectedConversationId,
      selectedConversation: this.selectedConversation,
      selectedMessages: this.selectedMessages.slice(),
      draft: this.draft,
      attachments: this.attachments.slice(),
      includeAppLogs: this.includeAppLogs,
      sheetVisible: this.sheetVisible,
      sending: this.sending,
      effects: this.effects.slice()
    };
  }
}
