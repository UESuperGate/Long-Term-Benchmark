import { AccountInstance } from './AccountInstance';

export class TranslateController {
  private readonly account: AccountInstance;
  uiLanguage: string = 'en';
  excludedLanguages: Set<string> = new Set<string>();
  translatedCache: Map<string, string> = new Map<string, string>();
  showingOriginal: boolean = false;

  constructor(account: AccountInstance) {
    this.account = account;
    const raw = this.account.storage.getString('translate', 'excluded');
    if (raw !== null && raw.length > 0) {
      this.excludedLanguages = new Set<string>(raw.split(','));
    }
  }

  shouldShowTranslateBar(chatLanguage: string): boolean {
    return chatLanguage !== this.uiLanguage && !this.excludedLanguages.has(chatLanguage);
  }

  excludeLanguage(lang: string): void {
    this.excludedLanguages.add(lang);
    const list: string[] = [];
    this.excludedLanguages.forEach((l: string) => list.push(l));
    this.account.storage.putString('translate', 'excluded', list.join(','));
  }

  translateMessages(chatId: string, messages: string[], shouldFail: boolean = false): string[] {
    const epoch = this.account.connections.currentEpoch();
    if (shouldFail || !this.account.connections.isEpochCurrent(epoch)) {
      return messages.slice();
    }
    const out: string[] = [];
    for (let i = 0; i < messages.length; i++) {
      const tr = `[${this.uiLanguage}] ${messages[i]}`;
      this.translatedCache.set(`${chatId}:${i}`, tr);
      out.push(tr);
    }
    this.showingOriginal = false;
    return out;
  }

  canTranslateEntireChat(): boolean {
    return this.account.isPremium;
  }
}
