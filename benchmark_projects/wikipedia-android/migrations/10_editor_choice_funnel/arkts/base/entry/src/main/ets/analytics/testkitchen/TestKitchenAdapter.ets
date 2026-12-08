/* Port of analytics/testkitchen/TestKitchenAdapter.kt (r/50600). */
import { WikipediaApp } from '../../WikipediaApp';
import { TestKitchenClient } from '../../sdk/Sdk';

export class TestKitchenAdapter {
  static client(): TestKitchenClient {
    return WikipediaApp.instance().testKitchenClient;
  }
}
