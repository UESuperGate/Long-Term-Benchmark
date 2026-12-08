/* Port of dataclient/WikiSite.kt (r/50610), reduced to the language wikis of wikipedia.org. */
package org.wikipedia.dataclient

class WikiSite(val authority: String) {
    val languageCode: String get() = authority.substringBefore('.')

    fun scheme(): String = DEFAULT_SCHEME

    fun authority(): String = authority

    fun dbName(): String = languageCode.replace("-", "_") + "wiki"

    companion object {
        const val DEFAULT_SCHEME = "https"
        const val BASE_DOMAIN = "wikipedia.org"

        fun forLanguageCode(languageCode: String) = WikiSite("$languageCode.$BASE_DOMAIN")
    }
}
