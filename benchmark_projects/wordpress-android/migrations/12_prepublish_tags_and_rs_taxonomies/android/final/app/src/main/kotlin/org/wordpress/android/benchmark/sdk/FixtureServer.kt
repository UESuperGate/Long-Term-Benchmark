/*
 * Fixture-backed leaves standing in for the WordPress REST API (FluxC and wordpress-rs),
 * TaxonomySqlUtils DB persistence, Dispatcher event bus, network state, analytics, and MainScheduler.
 */
package org.wordpress.android.benchmark.sdk

import org.json.JSONArray
import org.json.JSONObject
import org.wordpress.android.sdk.AnalyticsTrackerWrapper
import org.wordpress.android.sdk.AnyTerm
import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.Dispatcher
import org.wordpress.android.sdk.FetchTermsResponsePayload
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.OnTaxonomyChanged
import org.wordpress.android.sdk.OnTermUploaded
import org.wordpress.android.sdk.PostSyncObserver
import org.wordpress.android.sdk.RemoteTermPayload
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.SnackbarRouter
import org.wordpress.android.sdk.TaxonomyActionHandler
import org.wordpress.android.sdk.TaxonomySqlUtils
import org.wordpress.android.sdk.TaxonomySubscriber
import org.wordpress.android.sdk.TermContext
import org.wordpress.android.sdk.TermDeleteResponse
import org.wordpress.android.sdk.TermEndpointType
import org.wordpress.android.sdk.TermListParams
import org.wordpress.android.sdk.TermModel
import org.wordpress.android.sdk.TermsListResponse
import org.wordpress.android.sdk.ToastRouter
import org.wordpress.android.sdk.WpApiClientProvider
import org.wordpress.android.sdk.WpPostsEndpoint
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.sdk.WpTermsEndpoint

class EffectLog {
    val rows = JSONArray()
    fun emit(name: String, vararg fields: Pair<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (k, v) -> row.put(k, v ?: JSONObject.NULL) }
        rows.put(row)
    }
}

private class ServerTerm(
    val id: Long,
    val name: String,
    val slug: String,
    val parent: Long,
    val count: Long,
)

private class SiteTermBucket(
    val categories: MutableList<ServerTerm> = mutableListOf(),
    val tags: MutableList<ServerTerm> = mutableListOf(),
)

class FixtureServer(given: JSONObject, private val log: EffectLog) :
    WpApiClientProvider,
    WpTermsEndpoint,
    WpPostsEndpoint,
    TaxonomySqlUtils,
    Dispatcher,
    NetworkUtilsWrapper,
    MainScheduler,
    AnalyticsTrackerWrapper,
    SnackbarRouter,
    ToastRouter,
    PostSyncObserver {

    private val config = given.optJSONObject("server") ?: JSONObject()
    private val pageSize = config.optInt("pageSize", 20).coerceAtLeast(1)
    private val deferResponses = config.optBoolean("deferResponses", false)
    private val requireEditCap = config.optBoolean("requireEditCapabilityForEditContext", true)

    private var networkAvailable = given.optBoolean("network", true)
    private var now = given.optLong("nowMs", 1764000000000L)

    private var failingFetchPages = jsonIntSet(config.optJSONArray("failingFetchPages"))
    private var fetchErrorStatusCode: Int? = if (config.has("fetchErrorStatusCode") && !config.isNull("fetchErrorStatusCode")) {
        config.getInt("fetchErrorStatusCode")
    } else null
    private var failingCreateTerm = config.optBoolean("failingCreateTerm", false)
    private var createErrorStatusCode: Int? = if (config.has("createErrorStatusCode") && !config.isNull("createErrorStatusCode")) {
        config.getInt("createErrorStatusCode")
    } else null
    private var failingDeleteTermIds = jsonLongSet(config.optJSONArray("failingDeleteTermIds"))
    private var forbiddenDeleteTermIds = jsonLongSet(config.optJSONArray("forbiddenDeleteTermIds"))
    private var deleteReturnsFalseTermIds = jsonLongSet(config.optJSONArray("deleteReturnsFalseTermIds"))
    private var failingPostSync = config.optBoolean("failingPostSync", false)

    private val defaultSiteId = (given.optJSONObject("site")?.optInt("id", 1)) ?: 1
    private val buckets = mutableMapOf<Int, SiteTermBucket>()
    private val dbTerms = mutableListOf<TermModel>()
    private var nextAutoId = 1

    private val subscribers = mutableListOf<TaxonomySubscriber>()
    private val handlers = mutableListOf<TaxonomyActionHandler>()

    init {
        buckets[defaultSiteId] = SiteTermBucket(
            categories = parseServerTerms(config.optJSONArray("categories")),
            tags = parseServerTerms(config.optJSONArray("tags")),
        )
        config.optJSONObject("siteTermsBySiteId")?.let { mapObj ->
            val keys = mapObj.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                val sid = key.toIntOrNull() ?: continue
                val siteObj = mapObj.getJSONObject(key)
                buckets[sid] = SiteTermBucket(
                    categories = parseServerTerms(siteObj.optJSONArray("categories")),
                    tags = parseServerTerms(siteObj.optJSONArray("tags")),
                )
            }
        }
        given.optJSONArray("localTerms")?.let { arr ->
            for (i in 0 until arr.length()) {
                val t = arr.getJSONObject(i)
                val lid = t.optInt("id", nextAutoId)
                if (lid >= nextAutoId) nextAutoId = lid + 1
                dbTerms += TermModel(
                    id = lid,
                    localSiteId = t.optInt("localSiteId", defaultSiteId),
                    remoteTermId = t.getLong("remoteTermId"),
                    taxonomy = t.optString("taxonomy", "category"),
                    name = t.optString("name", ""),
                    slug = t.optString("slug", ""),
                    description = t.optString("description", ""),
                    parentRemoteId = t.optLong("parentRemoteId", 0L),
                    isHierarchical = t.optBoolean("isHierarchical", false),
                    postCount = t.optInt("postCount", 0),
                )
            }
        }
    }

    private fun parseServerTerms(arr: JSONArray?): MutableList<ServerTerm> {
        if (arr == null) return mutableListOf()
        return (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            val id = o.getLong("id")
            val name = o.optString("name", "Term $id")
            ServerTerm(
                id = id,
                name = name,
                slug = o.optString("slug", name.lowercase().replace(" ", "-")),
                parent = o.optLong("parent", 0L),
                count = o.optLong("count", 1L),
            )
        }.toMutableList()
    }

    private fun bucketFor(site: SiteModel, endpointType: TermEndpointType): MutableList<ServerTerm> {
        val bucket = buckets.getOrPut(site.id) { SiteTermBucket() }
        return when (endpointType) {
            TermEndpointType.CATEGORIES -> bucket.categories
            TermEndpointType.TAGS -> bucket.tags
        }
    }

    private fun taxonomyName(endpointType: TermEndpointType): String = when (endpointType) {
        TermEndpointType.CATEGORIES -> "category"
        TermEndpointType.TAGS -> "post_tag"
    }

    // --- WpApiClientProvider & WpTermsEndpoint ---------------------------------------------------------

    override fun getWpApiClient(site: SiteModel): WpTermsEndpoint = this

    override fun listWithEditContext(
        site: SiteModel,
        endpointType: TermEndpointType,
        params: TermListParams,
        callback: (WpRequestResult<TermsListResponse>) -> Unit,
    ): Cancellable {
        val tax = taxonomyName(endpointType)
        log.emit("fetchTerms", "siteId" to site.id, "taxonomy" to tax, "context" to "edit", "page" to params.page)
        return dispatch {
            if (requireEditCap && !site.hasCapabilityManageCategories) {
                callback(
                    WpRequestResult.WpError(
                        errorCode = "rest_forbidden_context",
                        errorMessage = "Sorry, you are not allowed to edit terms in this taxonomy.",
                        statusCode = 403,
                    )
                )
            } else {
                callback(serveTermPage(site, endpointType, params))
            }
        }
    }

    override fun listWithViewContext(
        site: SiteModel,
        endpointType: TermEndpointType,
        params: TermListParams,
        callback: (WpRequestResult<TermsListResponse>) -> Unit,
    ): Cancellable {
        val tax = taxonomyName(endpointType)
        log.emit("fetchTerms", "siteId" to site.id, "taxonomy" to tax, "context" to "view", "page" to params.page)
        return dispatch {
            callback(serveTermPage(site, endpointType, params))
        }
    }

    private fun serveTermPage(
        site: SiteModel,
        endpointType: TermEndpointType,
        params: TermListParams,
    ): WpRequestResult<TermsListResponse> {
        fetchErrorStatusCode?.let { code ->
            return WpRequestResult.WpError("rest_forbidden", "Unauthorized", statusCode = code)
        }
        if (params.page in failingFetchPages) {
            return WpRequestResult.WpError("request_failed", "Failed to fetch terms", statusCode = 500)
        }
        val tax = taxonomyName(endpointType)
        val search = params.search?.trim().orEmpty()
        val all = bucketFor(site, endpointType).filter {
            search.isEmpty() || it.name.contains(search, ignoreCase = true) || it.slug.contains(search, ignoreCase = true)
        }
        val start = ((params.page - 1) * pageSize).coerceAtLeast(0)
        val end = (start + pageSize).coerceAtMost(all.size)
        val slice = if (start < all.size) all.subList(start, end) else emptyList()
        val mapped = slice.map {
            AnyTerm(
                id = it.id,
                count = it.count,
                description = "",
                link = "${site.url}/$tax/${it.slug}/",
                name = it.name,
                slug = it.slug,
                taxonomy = tax,
                parent = if (endpointType == TermEndpointType.CATEGORIES) it.parent else null,
            )
        }
        val next = if (end < all.size) params.copy(page = params.page + 1) else null
        return WpRequestResult.Success(TermsListResponse(mapped, next))
    }

    override fun create(
        site: SiteModel,
        endpointType: TermEndpointType,
        name: String,
        parentId: Long?,
        callback: (WpRequestResult<AnyTerm>) -> Unit,
    ): Cancellable {
        val tax = taxonomyName(endpointType)
        log.emit("createTerm", "siteId" to site.id, "taxonomy" to tax, "termName" to name, "parentId" to (parentId ?: 0L))
        return dispatch {
            createErrorStatusCode?.let { code ->
                callback(WpRequestResult.WpError("rest_cannot_create", "Cannot create term", statusCode = code))
                return@dispatch
            }
            if (failingCreateTerm) {
                callback(WpRequestResult.WpError("create_failed", "Failed to create term", statusCode = 500))
                return@dispatch
            }
            val list = bucketFor(site, endpointType)
            val newId = (list.maxOfOrNull { it.id } ?: 0L) + 1L
            val slug = name.trim().lowercase().replace(" ", "-")
            val created = ServerTerm(newId, name.trim(), slug, parentId ?: 0L, 0L)
            list += created
            callback(
                WpRequestResult.Success(
                    AnyTerm(
                        id = created.id,
                        count = 0L,
                        description = "",
                        link = "${site.url}/$tax/$slug/",
                        name = created.name,
                        slug = created.slug,
                        taxonomy = tax,
                        parent = if (endpointType == TermEndpointType.CATEGORIES) created.parent else null,
                    )
                )
            )
        }
    }

    override fun delete(
        site: SiteModel,
        endpointType: TermEndpointType,
        termId: Long,
        callback: (WpRequestResult<TermDeleteResponse>) -> Unit,
    ): Cancellable {
        val tax = taxonomyName(endpointType)
        log.emit("deleteTerm", "siteId" to site.id, "taxonomy" to tax, "termId" to termId)
        return dispatch {
            if (termId in forbiddenDeleteTermIds) {
                callback(WpRequestResult.WpError("rest_cannot_delete", "Forbidden", statusCode = 403))
                return@dispatch
            }
            if (termId in failingDeleteTermIds) {
                callback(WpRequestResult.WpError("delete_failed", "Failed deleting term", statusCode = 500))
                return@dispatch
            }
            val list = bucketFor(site, endpointType)
            val found = list.firstOrNull { it.id == termId }
            if (found == null) {
                callback(WpRequestResult.WpError("rest_term_invalid", "Term does not exist.", statusCode = 404))
                return@dispatch
            }
            val prev = AnyTerm(
                id = found.id,
                count = found.count,
                name = found.name,
                slug = found.slug,
                taxonomy = tax,
                parent = if (endpointType == TermEndpointType.CATEGORIES) found.parent else null,
            )
            if (termId in deleteReturnsFalseTermIds) {
                callback(WpRequestResult.Success(TermDeleteResponse(deleted = false, previous = prev)))
                return@dispatch
            }
            list.remove(found)
            callback(WpRequestResult.Success(TermDeleteResponse(deleted = true, previous = prev)))
        }
    }

    // --- WpPostsEndpoint -------------------------------------------------------------------------------

    override fun updatePost(
        site: SiteModel,
        postId: Long,
        categoryIds: List<Long>,
        tagIds: List<Long>,
        tagNames: List<String>,
        status: String,
        callback: (WpRequestResult<Long>) -> Unit,
    ): Cancellable {
        log.emit(
            "publishPost",
            "postId" to postId,
            "status" to status,
            "categoryIds" to JSONArray(categoryIds),
            "tagNames" to JSONArray(tagNames),
        )
        return dispatch {
            if (failingPostSync) {
                callback(WpRequestResult.WpError("post_sync_failed", "Failed syncing post", statusCode = 500))
            } else {
                callback(WpRequestResult.Success(postId))
            }
        }
    }

    // --- TaxonomySqlUtils ------------------------------------------------------------------------------

    override fun insertOrUpdateTerm(term: TermModel): Int {
        val idx = dbTerms.indexOfFirst {
            (term.id > 0 && it.id == term.id) ||
                (it.remoteTermId == term.remoteTermId && it.localSiteId == term.localSiteId && it.taxonomy == term.taxonomy)
        }
        if (idx >= 0) {
            val preservedId = dbTerms[idx].id
            dbTerms[idx] = term.copy(id = preservedId)
            return 1
        }
        val assignedId = if (term.id > 0) {
            if (term.id >= nextAutoId) nextAutoId = term.id + 1
            term.id
        } else {
            nextAutoId++
        }
        dbTerms += term.copy(id = assignedId)
        return 1
    }

    override fun clearTaxonomyForSite(site: SiteModel, taxonomyName: String) {
        dbTerms.removeAll { it.localSiteId == site.id && it.taxonomy == taxonomyName }
    }

    override fun getTermsForSite(site: SiteModel, taxonomyName: String): List<TermModel> =
        dbTerms.filter { it.localSiteId == site.id && it.taxonomy == taxonomyName }
            .sortedBy { it.id }
            .map { it.copy() }

    override fun getTermByRemoteId(site: SiteModel, remoteTermId: Long, taxonomyName: String): TermModel? =
        dbTerms.firstOrNull {
            it.localSiteId == site.id && it.remoteTermId == remoteTermId && it.taxonomy == taxonomyName
        }?.copy()

    override fun removeTerm(term: TermModel): Int {
        val before = dbTerms.size
        dbTerms.removeAll {
            (term.id > 0 && it.id == term.id) ||
                (it.remoteTermId == term.remoteTermId && it.localSiteId == term.localSiteId && it.taxonomy == term.taxonomy)
        }
        return before - dbTerms.size
    }

    override fun getAllTerms(): List<TermModel> = dbTerms.sortedBy { it.id }.map { it.copy() }

    // --- Dispatcher ------------------------------------------------------------------------------------

    override fun register(subscriber: TaxonomySubscriber) {
        if (subscriber !in subscribers) subscribers += subscriber
    }

    override fun unregister(subscriber: TaxonomySubscriber) {
        subscribers -= subscriber
    }

    override fun registerHandler(handler: TaxonomyActionHandler) {
        if (handler !in handlers) handlers += handler
    }

    override fun dispatchFetchCategories(site: SiteModel) {
        handlers.toList().forEach { it.onFetchTerms(site, "category") }
    }

    override fun dispatchFetchTags(site: SiteModel) {
        handlers.toList().forEach { it.onFetchTerms(site, "post_tag") }
    }

    override fun dispatchFetchedTerms(payload: FetchTermsResponsePayload) {
        handlers.toList().forEach { it.onFetchedTerms(payload) }
    }

    override fun dispatchPushTerm(site: SiteModel, term: TermModel) {
        handlers.toList().forEach { it.onPushTerm(site, term) }
    }

    override fun dispatchPushedTerm(payload: RemoteTermPayload) {
        handlers.toList().forEach { it.onPushedTerm(payload) }
    }

    override fun dispatchDeleteTerm(site: SiteModel, term: TermModel) {
        handlers.toList().forEach { it.onDeleteTerm(site, term) }
    }

    override fun dispatchDeletedTerm(payload: RemoteTermPayload) {
        handlers.toList().forEach { it.onDeletedTerm(payload) }
    }

    override fun emitTaxonomyChanged(event: OnTaxonomyChanged) {
        subscribers.toList().forEach { it.onTaxonomyChanged(event) }
    }

    override fun emitTermUploaded(event: OnTermUploaded) {
        subscribers.toList().forEach { it.onTermUploaded(event) }
    }

    // --- Network, Clock, Analytics & Routers -----------------------------------------------------------

    private class Pending(val deliver: () -> Unit) {
        var cancelled = false
    }

    private val pending = mutableListOf<Pending>()

    private fun dispatch(deliver: () -> Unit): Cancellable {
        val req = Pending(deliver)
        if (deferResponses) pending += req else deliver()
        return Cancellable { req.cancelled = true }
    }

    fun respond(index: Int) {
        pending.removeAll { it.cancelled }
        if (index !in pending.indices) error("no pending request #$index")
        pending.removeAt(index).deliver()
    }

    fun respondAll() {
        while (true) {
            pending.removeAll { it.cancelled }
            if (pending.isEmpty()) return
            pending.removeAt(0).deliver()
        }
    }

    fun configure(patch: JSONObject) {
        if (patch.has("failingFetchPages")) failingFetchPages = jsonIntSet(patch.optJSONArray("failingFetchPages"))
        if (patch.has("fetchErrorStatusCode")) {
            fetchErrorStatusCode = if (patch.isNull("fetchErrorStatusCode")) null else patch.getInt("fetchErrorStatusCode")
        }
        if (patch.has("failingCreateTerm")) failingCreateTerm = patch.getBoolean("failingCreateTerm")
        if (patch.has("failingDeleteTermIds")) failingDeleteTermIds = jsonLongSet(patch.optJSONArray("failingDeleteTermIds"))
        if (patch.has("forbiddenDeleteTermIds")) forbiddenDeleteTermIds = jsonLongSet(patch.optJSONArray("forbiddenDeleteTermIds"))
        if (patch.has("deleteReturnsFalseTermIds")) deleteReturnsFalseTermIds = jsonLongSet(patch.optJSONArray("deleteReturnsFalseTermIds"))
        if (patch.has("failingPostSync")) failingPostSync = patch.getBoolean("failingPostSync")
    }

    fun setNetwork(available: Boolean) {
        networkAvailable = available
    }

    override fun isNetworkAvailable(): Boolean = networkAvailable

    private class Timer(val at: Long, val task: () -> Unit) {
        var cancelled = false
    }

    private val timers = mutableListOf<Timer>()

    override fun currentTimeMillis(): Long = now

    override fun postDelayed(delayMs: Long, task: () -> Unit): Cancellable {
        val timer = Timer(now + delayMs, task)
        timers += timer
        return Cancellable { timer.cancelled = true }
    }

    fun advance(ms: Long) {
        val target = now + ms
        while (true) {
            val next = timers.filter { !it.cancelled && it.at <= target }.minByOrNull { it.at } ?: break
            timers.remove(next)
            now = next.at
            next.task()
        }
        now = target
        timers.removeAll { it.cancelled }
    }

    override fun track(statName: String) {
        log.emit("analytics", "stat" to statName)
    }

    override fun showSnackbar(message: String) {
        log.emit("showSnackbar", "message" to message)
    }

    override fun showToast(message: String) {
        log.emit("showToast", "message" to message)
    }

    override fun onPostTagsUpdated(tagsCsv: String) {
        log.emit("updatePostTags", "tags" to tagsCsv)
    }

    private fun jsonIntSet(arr: JSONArray?): MutableSet<Int> {
        val out = mutableSetOf<Int>()
        if (arr != null) for (i in 0 until arr.length()) out += arr.getInt(i)
        return out
    }

    private fun jsonLongSet(arr: JSONArray?): MutableSet<Long> {
        val out = mutableSetOf<Long>()
        if (arr != null) for (i in 0 until arr.length()) out += arr.getLong(i)
        return out
    }
}
