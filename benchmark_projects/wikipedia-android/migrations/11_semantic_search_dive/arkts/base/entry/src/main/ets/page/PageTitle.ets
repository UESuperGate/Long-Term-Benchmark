import { WikiSite } from '../dataclient/WikiSite';

export class PageTitle {
  readonly text: string;
  readonly wikiSite: WikiSite;
  thumbUrl: string | null;
  description: string | null;
  fragment: string | null;

  constructor(
    text: string,
    wikiSite: WikiSite,
    thumbUrl: string | null = null,
    description: string | null = null,
    fragment: string | null = null
  ) {
    this.text = text;
    this.wikiSite = wikiSite;
    this.thumbUrl = thumbUrl;
    this.description = description;
    this.fragment = fragment;
  }

  prefixedText(): string {
    return this.text.replace(new RegExp(' ', 'g'), '_');
  }

  displayText(): string {
    return this.text.replace(new RegExp('_', 'g'), ' ');
  }

  equals(other: PageTitle | null): boolean {
    return other !== null && other.prefixedText() === this.prefixedText() && other.wikiSite.equals(this.wikiSite);
  }
}
