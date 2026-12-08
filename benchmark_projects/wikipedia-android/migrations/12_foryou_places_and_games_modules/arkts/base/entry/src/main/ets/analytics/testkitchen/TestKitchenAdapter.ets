import { PageTitle } from '../../page/PageTitle';

export class TestKitchenAdapter {
  static getPageData(pageTitle: PageTitle): Record<string, Object | null> {
    const data: Record<string, Object | null> = {
      'title': pageTitle.text,
      'language': pageTitle.wikiSite().languageCode
    };
    return data;
  }
}
