import { WikipediaApp } from '../../WikipediaApp';
import { ABTest } from '../ABTest';
import { PageTitle } from '../../page/PageTitle';
import { TestKitchenClient } from '../../sdk/Sdk';

export class TestKitchenAdapter {
  static client(): TestKitchenClient {
    return WikipediaApp.instance().testKitchenClient;
  }

  static submitExperimentExposure(abTest: ABTest): void {
    if (abTest.shouldInstrument()) {
      TestKitchenAdapter.client().submitExperimentExposure(abTest.name, abTest.getGroupName(), WikipediaApp.instance().appInstallID);
    }
  }

  static getPageData(pageTitle: PageTitle | null): Record<string, Object | null> | null {
    if (pageTitle === null) {
      return null;
    }
    const data: Record<string, Object | null> = {};
    data['page_title'] = pageTitle.prefixedText();
    data['wiki_db'] = pageTitle.wikiSite.dbName();
    return data;
  }
}
