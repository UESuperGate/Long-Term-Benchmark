package org.wikipedia.util

object L10nUtil {
    private val RTL_LANGS = setOf("ar", "arc", "arz", "azb", "bcc", "bqi", "ckb", "dv", "fa", "glk", "he", "iw", "khw", "ks", "ku", "lrc", "mzn", "nqo", "pnb", "ps", "sd", "ug", "ur", "yi")
    fun isLangRTL(lang: String): Boolean = lang.lowercase() in RTL_LANGS
}
