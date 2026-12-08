import { WikiSite } from '../dataclient/WikiSite';

export class PageTitle {
  text: string;
  wiki: WikiSite;
  thumbUrl: string | null;
  description: string | null;
  displayText: string;
  extract: string | null;
  fragment: string | null;

  constructor(
    text: string,
    wiki: WikiSite,
    thumbUrl: string | null = null,
    description: string | null = null,
    displayText: string | null = null,
    extract: string | null = null,
    fragment: string | null = null
  ) {
    this.text = text;
    this.wiki = wiki;
    this.thumbUrl = thumbUrl;
    this.description = description;
    this.displayText = displayText !== null ? displayText : text;
    this.extract = extract;
    this.fragment = fragment;
  }

  prefixedText(): string {
    return this.text.split(' ').join('_');
  }

  wikiSite(): WikiSite {
    return this.wiki;
  }
}
