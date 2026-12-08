package org.wikipedia

import org.wikipedia.database.AppDatabase
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.sdk.ActivityHost
import org.wikipedia.sdk.DailyGameHistoryStore
import org.wikipedia.sdk.DateProvider
import org.wikipedia.sdk.DialogHost
import org.wikipedia.sdk.MainScheduler
import org.wikipedia.sdk.PermissionHost
import org.wikipedia.sdk.PlatformUi
import org.wikipedia.sdk.PrefsIo
import org.wikipedia.sdk.TestKitchenClient
import org.wikipedia.sdk.WikiService

class LanguageState(
    val appLanguageCode: String,
    val appLanguageCodes: List<String>
) {
    private val variants = mapOf(
        "zh" to listOf("zh", "zh-hans", "zh-hant", "zh-cn", "zh-tw", "zh-hk"),
        "sr" to listOf("sr", "sr-ec", "sr-el"),
        "ku" to listOf("ku", "ku-latn", "ku-arab")
    )

    fun getLanguageVariants(languageCode: String): List<String>? = variants[languageCode]
}

class WikipediaApp(
    languageCode: String,
    languageCodes: List<String>,
    val localeCountry: String,
    val mainScheduler: MainScheduler,
    val service: WikiService,
    val prefsIo: PrefsIo,
    val permissions: PermissionHost,
    val dailyGameHistoryStore: DailyGameHistoryStore,
    val dateProvider: DateProvider,
    val testKitchenClient: TestKitchenClient,
    val activities: ActivityHost,
    val dialogs: DialogHost,
    val ui: PlatformUi,
    topicInterests: List<Pair<String, String>> = emptyList()
) {
    val languageState = LanguageState(languageCode, languageCodes)
    val wikiSite: WikiSite get() = WikiSite.forLanguageCode(languageState.appLanguageCode)
    val database = AppDatabase(dailyGameHistoryStore, topicInterests)

    companion object {
        lateinit var instance: WikipediaApp
    }
}
