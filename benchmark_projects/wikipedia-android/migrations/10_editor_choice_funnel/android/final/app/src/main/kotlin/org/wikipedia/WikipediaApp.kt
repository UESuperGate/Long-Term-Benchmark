/*
 * Port of WikipediaApp (r/50610): the application singleton that production code reaches the platform through.
 */
package org.wikipedia

import org.wikipedia.dataclient.WikiSite
import org.wikipedia.sdk.AccountSession
import org.wikipedia.sdk.ActivityHost
import org.wikipedia.sdk.DialogHost
import org.wikipedia.sdk.EventPlatformClient
import org.wikipedia.sdk.MainScheduler
import org.wikipedia.sdk.PlatformUi
import org.wikipedia.sdk.PrefsIo
import org.wikipedia.sdk.RemoteConfigStore
import org.wikipedia.sdk.TestKitchenClient
import org.wikipedia.sdk.WikiService

class WikipediaApp(
    val appInstallID: String,
    val languageCode: String,
    val mainScheduler: MainScheduler,
    val service: WikiService,
    val prefsIo: PrefsIo,
    val remoteConfigStore: RemoteConfigStore,
    val testKitchenClient: TestKitchenClient,
    val eventPlatformClient: EventPlatformClient,
    val account: AccountSession,
    val activities: ActivityHost,
    val dialogs: DialogHost,
    val ui: PlatformUi
) {
    val wikiSite: WikiSite get() = WikiSite.forLanguageCode(languageCode)

    /** `R.string.device_type`. */
    val deviceType: String get() = "phone"

    companion object {
        lateinit var instance: WikipediaApp
    }
}
