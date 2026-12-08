import { WikipediaApp } from '../WikipediaApp';

export class UriUtil {
  static visitInExternalBrowser(uri: string): void {
    WikipediaApp.instance().ui.visitInExternalBrowser(uri);
  }
}
