/* Port of dataclient/WikiSite.kt (r/50600), reduced to the language wikis of wikipedia.org. */
export class WikiSite {
  static readonly DEFAULT_SCHEME: string = 'https';
  static readonly BASE_DOMAIN: string = 'wikipedia.org';
  authorityValue: string;

  constructor(authority: string) {
    this.authorityValue = authority;
  }

  languageCode(): string {
    const dot = this.authorityValue.indexOf('.');
    return dot < 0 ? this.authorityValue : this.authorityValue.substring(0, dot);
  }

  scheme(): string {
    return WikiSite.DEFAULT_SCHEME;
  }

  authority(): string {
    return this.authorityValue;
  }

  dbName(): string {
    return this.languageCode().replace(new RegExp('-', 'g'), '_') + 'wiki';
  }

  static forLanguageCode(languageCode: string): WikiSite {
    return new WikiSite(`${languageCode}.${WikiSite.BASE_DOMAIN}`);
  }
}
