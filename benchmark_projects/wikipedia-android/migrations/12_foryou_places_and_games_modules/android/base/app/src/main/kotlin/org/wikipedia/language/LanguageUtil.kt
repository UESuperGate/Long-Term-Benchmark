package org.wikipedia.language

import org.wikipedia.WikipediaApp

object LanguageUtil {
    fun getSupportedLanguageCodes(list: List<String>): List<String> {
        return list.flatMap { langCode ->
            WikipediaApp.instance.languageState.getLanguageVariants(langCode) ?: listOf(langCode)
        }
    }
}
