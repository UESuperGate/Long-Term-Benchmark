export class WikiSite {
  readonly languageCode: string;

  constructor(languageCode: string) {
    this.languageCode = languageCode;
  }

  dbName(): string {
    return `${this.languageCode}wiki`;
  }

  equals(other: WikiSite | null): boolean {
    return other !== null && other.languageCode === this.languageCode;
  }

  static forLanguageCode(languageCode: string): WikiSite {
    return new WikiSite(languageCode);
  }
}
