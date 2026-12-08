package org.wikipedia.dataclient

data class WikiSite(val languageCode: String) {
    fun dbName(): String = "${languageCode.replace("-", "_")}wiki"

    companion object {
        fun forLanguageCode(languageCode: String): WikiSite = WikiSite(languageCode)
    }
}
