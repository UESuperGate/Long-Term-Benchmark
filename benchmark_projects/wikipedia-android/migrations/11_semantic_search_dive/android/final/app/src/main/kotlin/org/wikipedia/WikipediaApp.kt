package org.wikipedia

import org.wikipedia.dataclient.WikiSite
import org.wikipedia.sdk.ActivityHost
import org.wikipedia.sdk.DialogHost
import org.wikipedia.sdk.MainScheduler
import org.wikipedia.sdk.PlatformUi
import org.wikipedia.sdk.PrefsIo
import org.wikipedia.sdk.RemoteConfigStore
import org.wikipedia.sdk.TestKitchenClient
import org.wikipedia.sdk.WikiService

class LanguageState(
    val appLanguageCode: String,
    val appLanguageCodes: List<String>
)

class WikipediaApp(
    val appInstallID: String,
    languageCode: String,
    languageCodes: List<String>,
    val mainScheduler: MainScheduler,
    val service: WikiService,
    val prefsIo: PrefsIo,
    val remoteConfigStore: RemoteConfigStore,
    val testKitchenClient: TestKitchenClient,
    val activities: ActivityHost,
    val dialogs: DialogHost,
    val ui: PlatformUi
) {
    val languageState = LanguageState(languageCode, languageCodes)
    val wikiSite: WikiSite get() = WikiSite.forLanguageCode(languageState.appLanguageCode)

    companion object {
        lateinit var instance: WikipediaApp
    }
}
