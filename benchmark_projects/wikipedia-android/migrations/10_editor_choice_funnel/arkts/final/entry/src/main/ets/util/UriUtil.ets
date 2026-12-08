/* Port of util/UriUtil.kt (r/50610). */
import { WikipediaApp } from '../WikipediaApp';

export class UriUtil {
  /** java.net.URLEncoder.encode(url, "UTF-8") with plus signs converted to encoded spaces. */
  static encodeURL(url: string): string {
    return encodeURIComponent(url)
      .replace(new RegExp('!', 'g'), '%21')
      .replace(new RegExp('\'', 'g'), '%27')
      .replace(new RegExp('\\(', 'g'), '%28')
      .replace(new RegExp('\\)', 'g'), '%29')
      .replace(new RegExp('~', 'g'), '%7E');
  }

  static removeInternalLinkPrefix(link: string): string {
    return link.replace(new RegExp('/wiki/|/zh.*?/'), '');
  }

  static visitInExternalBrowser(uri: string): void {
    WikipediaApp.instance().ui.visitInExternalBrowser(uri);
  }
}
