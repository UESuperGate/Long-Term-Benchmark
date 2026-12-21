import { AccountInstance } from './AccountInstance';

export interface BusinessLinkEntry {
  slug: string;
  prefill: string;
  clicks: number;
}

export interface QuickReplyEntry {
  shortcut: string;
  text: string;
}

export class BusinessSuiteController {
  private readonly account: AccountInstance;
  timezoneId: string = 'UTC';
  open24x7: boolean = false;
  businessLinks: BusinessLinkEntry[] = [];
  quickReplies: QuickReplyEntry[] = [];
  awayOfflineOnly: boolean = true;
  connectedBotUsername: string = '';
  botCanReply: boolean = false;

  constructor(account: AccountInstance) {
    this.account = account;
    this.restore();
  }

  saveOpeningHours(timezone: string, is24x7: boolean, save: boolean, shouldFail: boolean = false): boolean {
    if (!save || shouldFail) {
      return false;
    }
    this.timezoneId = timezone;
    this.open24x7 = is24x7;
    this.persist();
    return true;
  }

  createBusinessLink(slug: string, prefill: string): boolean {
    if (slug.trim().length === 0) {
      return false;
    }
    this.businessLinks.push({ slug: slug.trim(), prefill, clicks: 0 });
    this.persist();
    return true;
  }

  saveQuickReply(shortcut: string, text: string): boolean {
    if (shortcut.trim().length === 0 || shortcut.indexOf(' ') >= 0) {
      return false;
    }
    this.quickReplies.push({ shortcut: shortcut.trim(), text });
    this.persist();
    return true;
  }

  connectChatbot(username: string, isBusinessBot: boolean, canReply: boolean, shouldFail: boolean = false): boolean {
    if (!isBusinessBot || shouldFail) {
      return false;
    }
    this.connectedBotUsername = username;
    this.botCanReply = canReply;
    this.persist();
    return true;
  }

  disconnectChatbot(confirm: boolean): boolean {
    if (!confirm) {
      return false;
    }
    this.connectedBotUsername = '';
    this.botCanReply = false;
    this.persist();
    return true;
  }

  private persist(): void {
    this.account.storage.putString('biz', 'tz', this.timezoneId);
    this.account.storage.putBoolean('biz', 'open24x7', this.open24x7);
    this.account.storage.putJson('biz', 'links', JSON.stringify(this.businessLinks));
    this.account.storage.putJson('biz', 'qreplies', JSON.stringify(this.quickReplies));
    this.account.storage.putString('biz', 'bot', this.connectedBotUsername);
  }

  private restore(): void {
    const tz = this.account.storage.getString('biz', 'tz');
    if (tz !== null) {
      this.timezoneId = tz;
    }
    this.open24x7 = this.account.storage.getBoolean('biz', 'open24x7', false);
    const lRaw = this.account.storage.getJson('biz', 'links');
    if (lRaw !== null) {
      this.businessLinks = JSON.parse(lRaw) as BusinessLinkEntry[];
    }
    const qRaw = this.account.storage.getJson('biz', 'qreplies');
    if (qRaw !== null) {
      this.quickReplies = JSON.parse(qRaw) as QuickReplyEntry[];
    }
    const bot = this.account.storage.getString('biz', 'bot');
    if (bot !== null) {
      this.connectedBotUsername = bot;
    }
  }
}
