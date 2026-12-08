/* Port of analytics/testkitchen/TestKitchenAdapter.kt (r/50610). */
package org.wikipedia.analytics.testkitchen

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.TestKitchenClient

object TestKitchenAdapter {
    val client: TestKitchenClient get() = WikipediaApp.instance.testKitchenClient
}
