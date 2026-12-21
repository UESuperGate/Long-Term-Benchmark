import { AccountInstance } from './AccountInstance';

export class HashtagAndFactCheckController {
  private readonly account: AccountInstance;
  hashtagResults: string[] = [];
  birthdayText: string = '';

  constructor(account: AccountInstance) {
    this.account = account;
    const bd = this.account.storage.getString('profile', 'birthday');
    if (bd !== null) {
      this.birthdayText = bd;
    }
  }

  searchHashtag(tag: string, pageItems: string[], shouldFail: boolean = false): boolean {
    if (shouldFail || tag.trim().length === 0) {
      return false;
    }
    const seen = new Set<string>(this.hashtagResults);
    for (let i = 0; i < pageItems.length; i++) {
      if (!seen.has(pageItems[i])) {
        seen.add(pageItems[i]);
        this.hashtagResults.push(pageItems[i]);
      }
    }
    return true;
  }

  setBirthday(dateStr: string): boolean {
    this.birthdayText = dateStr;
    this.account.storage.putString('profile', 'birthday', dateStr);
    return true;
  }
}
