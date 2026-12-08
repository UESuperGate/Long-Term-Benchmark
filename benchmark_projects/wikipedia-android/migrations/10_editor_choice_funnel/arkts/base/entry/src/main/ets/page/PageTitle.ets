/* Port of page/PageTitle.kt (r/50600), reduced to main-namespace titles. */
import { WikiSite } from '../dataclient/WikiSite';
import { Uri } from '../util/Uri';
import { UriUtil } from '../util/UriUtil';

export class PageTitle {
  text: string;
  wikiSite: WikiSite;

  constructor(text: string, wikiSite: WikiSite) {
    this.text = text.replace(new RegExp(' ', 'g'), '_');
    this.wikiSite = wikiSite;
  }

  prefixedText(): string {
    return this.text;
  }

  /** Namespace code of the title (main namespace). */
  namespaceCode(): number {
    return 0;
  }

  getWebApiUrl(fragment: string | null): string {
    return `${this.wikiSite.scheme()}://${this.wikiSite.authority()}/w/index.php?title=${UriUtil.encodeURL(this.prefixedText())}&${fragment}`;
  }

  equals(other: PageTitle | null): boolean {
    return other !== null && other.text === this.text && other.wikiSite.authority() === this.wikiSite.authority();
  }

  static titleForInternalLink(internalLink: string | null, wiki: WikiSite): PageTitle {
    // Strip the /wiki/ from the href
    return new PageTitle(UriUtil.removeInternalLinkPrefix(internalLink ?? ''), wiki);
  }

  static titleForUri(uri: Uri, wiki: WikiSite): PageTitle {
    let path = uri.path;
    if (uri.fragment !== null && uri.fragment.length > 0) {
      path += '#' + uri.fragment;
    }
    return PageTitle.titleForInternalLink(path, wiki);
  }
}
