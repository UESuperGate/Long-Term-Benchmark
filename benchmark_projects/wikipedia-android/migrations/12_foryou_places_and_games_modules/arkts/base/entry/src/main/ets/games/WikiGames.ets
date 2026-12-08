import { LanguageUtil } from '../language/LanguageUtil';

export class WikiGameEntry {
  readonly ordinal: number;
  readonly name: string;
  readonly title: string;
  private readonly baseLanguages: string[];

  constructor(ordinal: number, name: string, title: string, baseLanguages: string[]) {
    this.ordinal = ordinal;
    this.name = name;
    this.title = title;
    this.baseLanguages = baseLanguages;
  }

  supportLanguages(): string[] {
    return LanguageUtil.getSupportedLanguageCodes(this.baseLanguages);
  }

  isLangSupported(langCodes: string[]): boolean {
    const supported = this.supportLanguages();
    for (let i = 0; i < langCodes.length; i++) {
      if (supported.indexOf(langCodes[i]) >= 0) {
        return true;
      }
    }
    return false;
  }
}

export class WikiGames {
  static readonly WHICH_CAME_FIRST: WikiGameEntry = new WikiGameEntry(
    0,
    'WHICH_CAME_FIRST',
    'Which came first?',
    ['en', 'de', 'fr', 'es', 'pt', 'ru', 'ar', 'tr', 'zh']
  );

  static entries(): WikiGameEntry[] {
    return [WikiGames.WHICH_CAME_FIRST];
  }
}

export enum PlayTypes {
  PLAYED_ON_SAME_DAY = 0,
  PLAYED_ON_ARCHIVE = 1
}
