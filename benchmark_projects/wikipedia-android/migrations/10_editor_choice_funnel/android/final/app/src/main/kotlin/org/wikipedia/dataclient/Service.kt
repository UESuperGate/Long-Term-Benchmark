/* Port of the authority helpers of dataclient/Service.kt (r/50610). */
package org.wikipedia.dataclient

object Service {
    private const val BASE_AUTHORITY_WIKIMEDIA = "wikimedia.org"
    private const val BASE_AUTHORITY_WIKIDATA = "wikidata.org"

    fun isWikimediaAuthority(authority: String?): Boolean {
        return !authority.isNullOrEmpty() &&
                (authority == WikiSite.BASE_DOMAIN || authority.endsWith(".${WikiSite.BASE_DOMAIN}") ||
                        authority == BASE_AUTHORITY_WIKIMEDIA || authority.endsWith(".$BASE_AUTHORITY_WIKIMEDIA") ||
                        authority == BASE_AUTHORITY_WIKIDATA || authority.endsWith(".$BASE_AUTHORITY_WIKIDATA"))
    }
}
