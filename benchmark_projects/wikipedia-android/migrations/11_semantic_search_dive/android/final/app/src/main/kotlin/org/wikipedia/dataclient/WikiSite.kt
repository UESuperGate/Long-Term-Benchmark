package org.wikipedia.dataclient

class WikiSite(val languageCode: String) {
    fun dbName(): String = "${languageCode}wiki"

    override fun equals(other: Any?): Boolean = other is WikiSite && other.languageCode == languageCode
    override fun hashCode(): Int = languageCode.hashCode()

    companion object {
        fun forLanguageCode(languageCode: String): WikiSite = WikiSite(languageCode)
    }
}
