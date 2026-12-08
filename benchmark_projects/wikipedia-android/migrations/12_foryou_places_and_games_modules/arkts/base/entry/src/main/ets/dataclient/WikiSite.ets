export class WikiSite {
  readonly languageCode: string;

  constructor(languageCode: string) {
    this.languageCode = languageCode;
  }

  dbName(): string {
    return `${this.languageCode.replace('-', '_')}wiki`;
  }

  static forLanguageCode(languageCode: string): WikiSite {
    return new WikiSite(languageCode);
  }
}
