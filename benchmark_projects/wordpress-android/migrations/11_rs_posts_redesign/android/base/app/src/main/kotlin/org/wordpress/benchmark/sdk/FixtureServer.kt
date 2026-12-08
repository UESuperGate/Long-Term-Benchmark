/*
 * Fixture-backed leaves standing in for the WordPress REST API (FluxC and wordpress-rs), WP.com stats,
 * preferences, feature flags, network state and the main-thread clock. Production code only sees the
 * interfaces from org.wordpress.android.sdk. Every request is appended to the effect log when sent.
 */
package org.wordpress.benchmark.sdk

import org.json.JSONArray
import org.json.JSONObject
import org.wordpress.android.sdk.AccountModel
import org.wordpress.android.sdk.AccountStore
import org.wordpress.android.sdk.AnyPostWithEditContext
import org.wordpress.android.sdk.AppPrefsWrapper
import org.wordpress.android.sdk.AuthorFilterSelection
import org.wordpress.android.sdk.BlazeFeatureUtils
import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.CollectionListInfo
import org.wordpress.android.sdk.CollectionListState
import org.wordpress.android.sdk.CommentStub
import org.wordpress.android.sdk.CommentsBatchResponse
import org.wordpress.android.sdk.Dispatcher
import org.wordpress.android.sdk.DisplayMetricsProvider
import org.wordpress.android.sdk.FluxCPostStatus
import org.wordpress.android.sdk.FluxCResult
import org.wordpress.android.sdk.LegacyPostsPage
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.sdk.MediaItem
import org.wordpress.android.sdk.MediaSizeItem
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.ObservablePostCollection
import org.wordpress.android.sdk.OnPostChanged
import org.wordpress.android.sdk.OnPostUploaded
import org.wordpress.android.sdk.PostChangeSubscriber
import org.wordpress.android.sdk.PostCollectionItem
import org.wordpress.android.sdk.PostCommentStatus
import org.wordpress.android.sdk.PostEndpointType
import org.wordpress.android.sdk.PostItemState
import org.wordpress.android.sdk.PostListFilter
import org.wordpress.android.sdk.PostModel
import org.wordpress.android.sdk.PostSqlUtils
import org.wordpress.android.sdk.PostStore
import org.wordpress.android.sdk.PostViewsDataResult
import org.wordpress.android.sdk.RequestExecutionErrorReason
import org.wordpress.android.sdk.RsApiException
import org.wordpress.android.sdk.RsPostStatus
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.StatsDataSource
import org.wordpress.android.sdk.UserItem
import org.wordpress.android.sdk.WpApiParamOrder
import org.wordpress.android.sdk.WpComWpRsFeatureConfig
import org.wordpress.android.sdk.WpCommentsEndpoint
import org.wordpress.android.sdk.WpErrorCode
import org.wordpress.android.sdk.WpMediaEndpoint
import org.wordpress.android.sdk.WpPostsEndpoint
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.sdk.WpService
import org.wordpress.android.sdk.WpServiceProvider
import org.wordpress.android.sdk.WpUsersEndpoint

class EffectLog {
    val rows = JSONArray()
    fun emit(name: String, vararg fields: Pair<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (k, v) -> row.put(k, v ?: JSONObject.NULL) }
        rows.put(row)
    }
}

private class ServerPost(
    val id: Long,
    var title: String,
    var excerpt: String,
    var status: String,
    var dateGmtMs: Long,
    var modifiedGmt: String,
    var link: String,
    var authorId: Long,
    var featuredMediaId: Long,
    var sticky: Boolean,
    var hasPassword: Boolean,
    var commentsOpen: Boolean,
)

private class ServerComment(val id: Long, val postId: Long, val status: String)

private data class ListFailure(
    val message: String?,
    val reason: RequestExecutionErrorReason?,
    val errorCode: WpErrorCode?,
)

class FixtureServer(given: JSONObject, private val log: EffectLog) :
    WpServiceProvider,
    PostStore,
    PostSqlUtils,
    AccountStore,
    AppPrefsWrapper,
    WpComWpRsFeatureConfig,
    BlazeFeatureUtils,
    DisplayMetricsProvider,
    Dispatcher,
    StatsDataSource,
    NetworkUtilsWrapper,
    MainScheduler {

    private val config = given.optJSONObject("server") ?: JSONObject()
    private val pageSize = config.optInt("pageSize", 20)
    private val deferResponses = config.optBoolean("deferResponses", false)
    private val reportTotalUnknown = config.optBoolean("reportTotalUnknown", false)
    private val commentBatchLimit = config.optInt("commentBatchLimit", 100)
    private val failingPostIds = jsonLongSet(config.optJSONArray("failingPostIds"))
    private val failingMediaIds = jsonLongSet(config.optJSONArray("failingMediaIds"))
    private val failingCommentCountPostIds = jsonLongSet(config.optJSONArray("failingCommentCountPostIds"))

    private val posts = (config.optJSONArray("posts") ?: JSONArray()).let { arr ->
        (0 until arr.length()).map { parseServerPost(arr.getJSONObject(it)) }.toMutableList()
    }
    private val mediaItems = (config.optJSONArray("media") ?: JSONArray()).let { arr ->
        (0 until arr.length()).map { arr.getJSONObject(it) }.associate { m ->
            val sizesArr = m.optJSONArray("sizes") ?: JSONArray()
            val sizes = (0 until sizesArr.length()).map { i ->
                val s = sizesArr.getJSONObject(i)
                MediaSizeItem(s.getInt("width"), s.getInt("height"), s.getString("url"))
            }
            val item = MediaItem(
                id = m.getLong("id"),
                sourceUrl = m.getString("sourceUrl"),
                width = m.optInt("width", 1200),
                height = m.optInt("height", 800),
                sizes = sizes,
            )
            item.id to item
        }.toMutableMap()
    }
    private val users = (config.optJSONArray("users") ?: JSONArray()).let { arr ->
        (0 until arr.length()).map { arr.getJSONObject(it) }.associate { u ->
            u.getLong("id") to UserItem(u.getLong("id"), u.getString("name"))
        }.toMutableMap()
    }
    private val publishedAuthorIds: List<Long>? = if (config.has("publishedAuthorIds") && !config.isNull("publishedAuthorIds")) {
        val arr = config.getJSONArray("publishedAuthorIds")
        (0 until arr.length()).map { arr.getLong(it) }
    } else {
        null
    }
    private val comments = (config.optJSONArray("comments") ?: JSONArray()).let { arr ->
        (0 until arr.length()).map { arr.getJSONObject(it) }.map { c ->
            ServerComment(c.getLong("id"), c.getLong("postId"), c.optString("status", "approved"))
        }.toMutableList()
    }
    private val viewCounts = mutableMapOf<Long, Long>().apply {
        val obj = config.optJSONObject("viewCounts") ?: JSONObject()
        val keys = obj.keys()
        while (keys.hasNext()) {
            val k = keys.next()
            put(k.toLong(), obj.getLong(k))
        }
    }

    private var networkAvailable = given.optBoolean("network", true)
    private var nextListFailure: ListFailure? = null

    private val enabledFlags: Set<String> = (given.optJSONArray("featureFlags") ?: JSONArray()).let { arr ->
        (0 until arr.length()).map { arr.getString(it) }.toSet()
    }

    override val account: AccountModel? = if (given.has("account") && !given.isNull("account")) {
        val acc = given.getJSONObject("account")
        AccountModel(
            userId = acc.optLong("userId", 0L),
            avatarUrl = acc.optString("avatarUrl").takeIf { it.isNotEmpty() },
            accessToken = acc.optString("accessToken").takeIf { it.isNotEmpty() },
        )
    } else {
        null
    }

    private val prefsJson = given.optJSONObject("preferences") ?: JSONObject()
    override var postListAuthorSelection: AuthorFilterSelection = AuthorFilterSelection.valueOf(
        prefsJson.optString("postListAuthorSelection", AuthorFilterSelection.EVERYONE.name)
    )
    override var isContentListCondensed: Boolean = prefsJson.optBoolean("isContentListCondensed", false)

    override fun isEnabled(): Boolean = "android_wp_rs_wpcom" in enabledFlags

    override fun isSiteBlazeEligible(site: SiteModel): Boolean = site.isWpCom

    override val density: Float = 2f
    override val widthPixels: Int = 1080

    private val fluxcPosts = mutableListOf<PostModel>()
    private var nextLocalPostId = 1
    private val subscribers = mutableSetOf<PostChangeSubscriber>()

    override fun register(subscriber: PostChangeSubscriber) {
        subscribers += subscriber
    }

    override fun unregister(subscriber: PostChangeSubscriber) {
        subscribers -= subscriber
    }

    fun emitOnPostChanged(event: OnPostChanged) {
        subscribers.toList().forEach { it.onPostChanged(event) }
    }

    fun emitOnPostUploaded(event: OnPostUploaded) {
        subscribers.toList().forEach { it.onPostUploaded(event) }
    }

    // --- async queue & clock -------------------------------------------------------------------------------

    private class Pending(val deliver: () -> Unit) {
        var cancelled = false
    }

    private val pending = mutableListOf<Pending>()

    private fun dispatch(deliver: () -> Unit): Cancellable {
        val request = Pending(deliver)
        if (deferResponses) pending += request else deliver()
        return Cancellable { request.cancelled = true }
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

    fun failNextList(message: String?, reasonName: String?, errorCodeName: String?) {
        val reason = reasonName?.takeIf { it.isNotEmpty() }?.let { RequestExecutionErrorReason.valueOf(it) }
        val errorCode = errorCodeName?.takeIf { it.isNotEmpty() }?.let { parseErrorCode(it) }
        nextListFailure = ListFailure(message, reason, errorCode)
    }

    fun insertPost(json: JSONObject) {
        posts.add(0, parseServerPost(json))
    }

    fun setNetwork(available: Boolean) {
        networkAvailable = available
    }

    override fun isNetworkAvailable() = networkAvailable

    private class Timer(val at: Long, val task: () -> Unit) {
        var cancelled = false
    }

    private var now = given.optLong("nowMs", 1764000000000L)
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

    // --- helpers -------------------------------------------------------------------------------------------

    private fun parseServerPost(json: JSONObject): ServerPost {
        val id = json.getLong("id")
        return ServerPost(
            id = id,
            title = json.optString("title", "Post $id"),
            excerpt = json.optString("excerpt", ""),
            status = json.optString("status", "publish"),
            dateGmtMs = json.optLong("dateGmtMs", now - 3600_000L),
            modifiedGmt = json.optString("modifiedGmt", "2026-11-24T12:00:00Z"),
            link = json.optString("link", "https://example.blog/post-$id/"),
            authorId = json.optLong("authorId", 0L),
            featuredMediaId = json.optLong("featuredMediaId", 0L),
            sticky = json.optBoolean("sticky", false),
            hasPassword = json.optBoolean("hasPassword", false),
            commentsOpen = json.optBoolean("commentsOpen", true),
        )
    }

    private fun rsStatus(value: String): RsPostStatus = when (value) {
        "publish" -> RsPostStatus.Publish
        "draft" -> RsPostStatus.Draft
        "pending" -> RsPostStatus.Pending
        "private" -> RsPostStatus.Private
        "future" -> RsPostStatus.Future
        "trash" -> RsPostStatus.Trash
        else -> RsPostStatus.Custom(value)
    }

    private fun ServerPost.toEntity() = AnyPostWithEditContext(
        id = id,
        titleRaw = title,
        titleRendered = title,
        excerptRaw = excerpt,
        excerptRendered = excerpt,
        dateGmtMs = dateGmtMs,
        modifiedGmt = modifiedGmt,
        link = link,
        author = if (authorId == 0L) null else authorId,
        featuredMedia = if (featuredMediaId == 0L) null else featuredMediaId,
        password = if (hasPassword) "secret" else null,
        commentStatus = if (commentsOpen) PostCommentStatus.OPEN else PostCommentStatus.CLOSED,
        status = rsStatus(status),
        sticky = sticky,
    )

    private fun queryPosts(filter: PostListFilter): List<ServerPost> {
        val statusValues = filter.status.map { it.value }.toSet()
        val search = filter.search?.trim()
        val filtered = posts.filter { post ->
            (statusValues.isEmpty() || "any" in statusValues || post.status in statusValues) &&
                (filter.author.isEmpty() || post.authorId in filter.author) &&
                (search.isNullOrEmpty() || post.title.contains(search, ignoreCase = true) || post.excerpt.contains(search, ignoreCase = true))
        }
        return if (filter.order == WpApiParamOrder.ASC) {
            filtered.sortedWith(compareBy<ServerPost> { it.dateGmtMs }.thenBy { it.id })
        } else {
            filtered.sortedWith(compareByDescending<ServerPost> { it.dateGmtMs }.thenByDescending { it.id })
        }
    }

    private fun failAsResult(failure: ListFailure): WpRequestResult<Nothing> {
        return when {
            failure.reason != null -> WpRequestResult.RequestExecutionFailed(failure.reason, errorMessage = failure.message)
            failure.errorCode != null -> WpRequestResult.WpError(failure.message ?: "error", errorCode = failure.errorCode)
            else -> WpRequestResult.WpError(failure.message ?: "request_failed_message")
        }
    }

    // --- ObservablePostCollection --------------------------------------------------------------------------

    private inner class FixturePostCollection(
        private val filter: PostListFilter,
        private val perPage: Int,
    ) : ObservablePostCollection {
        private var closed = false
        private val dataObservers = mutableListOf<() -> Unit>()
        private val listInfoObservers = mutableListOf<() -> Unit>()
        private var items: List<PostCollectionItem> = emptyList()
        private var currentPage = 0
        private var info = CollectionListInfo(CollectionListState.IDLE, hasMorePages = false)

        private fun notifyData() {
            if (!closed) dataObservers.toList().forEach { it() }
        }

        private fun notifyListInfo() {
            if (!closed) listInfoObservers.toList().forEach { it() }
        }

        private fun effectivePageSize(): Int = minOf(perPage, pageSize)

        override fun refresh(callback: (WpRequestResult<Unit>) -> Unit): Cancellable {
            log.emit(
                "listPosts",
                "status" to JSONArray(filter.status.map { it.value }),
                "order" to filter.order.name,
                "search" to filter.search,
                "authorIds" to JSONArray(filter.author),
                "page" to 1,
            )
            info = CollectionListInfo(CollectionListState.FETCHING_FIRST_PAGE, info.hasMorePages)
            notifyListInfo()
            val failure = nextListFailure.also { nextListFailure = null }
            return dispatch {
                if (closed) return@dispatch
                if (failure != null) {
                    info = CollectionListInfo(CollectionListState.ERROR, info.hasMorePages)
                    notifyListInfo()
                    callback(failAsResult(failure))
                    return@dispatch
                }
                val matching = queryPosts(filter)
                val size = effectivePageSize()
                val pageItems = matching.take(size).map { PostCollectionItem(it.id, PostItemState.Fresh(it.toEntity())) }
                val hasMore = if (reportTotalUnknown) pageItems.size == size else size < matching.size
                items = pageItems
                currentPage = 1
                info = CollectionListInfo(CollectionListState.IDLE, hasMorePages = hasMore)
                notifyData()
                notifyListInfo()
                callback(WpRequestResult.Success(Unit))
            }
        }

        override fun loadNextPage(callback: (WpRequestResult<Unit>) -> Unit): Cancellable {
            val nextPage = currentPage + 1
            log.emit(
                "listPosts",
                "status" to JSONArray(filter.status.map { it.value }),
                "order" to filter.order.name,
                "search" to filter.search,
                "authorIds" to JSONArray(filter.author),
                "page" to nextPage,
            )
            info = CollectionListInfo(CollectionListState.FETCHING_NEXT_PAGE, info.hasMorePages)
            notifyListInfo()
            val failure = nextListFailure.also { nextListFailure = null }
            return dispatch {
                if (closed) return@dispatch
                if (failure != null) {
                    info = CollectionListInfo(CollectionListState.ERROR, info.hasMorePages)
                    notifyListInfo()
                    callback(failAsResult(failure))
                    return@dispatch
                }
                val matching = queryPosts(filter)
                val size = effectivePageSize()
                val from = (nextPage - 1) * size
                if (from >= matching.size) {
                    info = CollectionListInfo(CollectionListState.IDLE, hasMorePages = false)
                    notifyListInfo()
                    callback(WpRequestResult.WpError("invalid page", errorCode = WpErrorCode.PostInvalidPageNumber))
                    return@dispatch
                }
                val existingIds = items.map { it.id }.toSet()
                val pageItems = matching.drop(from).take(size)
                    .filter { it.id !in existingIds }
                    .map { PostCollectionItem(it.id, PostItemState.Fresh(it.toEntity())) }
                val hasMore = if (reportTotalUnknown) pageItems.size == size else from + size < matching.size
                items = items + pageItems
                currentPage = nextPage
                info = CollectionListInfo(CollectionListState.IDLE, hasMorePages = hasMore)
                notifyData()
                notifyListInfo()
                callback(WpRequestResult.Success(Unit))
            }
        }

        override fun loadItems(): List<PostCollectionItem> = items

        override fun listInfo(): CollectionListInfo = info

        override fun addDataObserver(observer: () -> Unit) {
            dataObservers += observer
        }

        override fun addListInfoObserver(observer: () -> Unit) {
            listInfoObservers += observer
        }

        override fun close() {
            closed = true
            dataObservers.clear()
            listInfoObservers.clear()
        }
    }

    // --- WpService -----------------------------------------------------------------------------------------

    private val postsEndpoint = object : WpPostsEndpoint {
        override fun getObservablePostMetadataCollectionWithEditContext(
            endpointType: PostEndpointType,
            filter: PostListFilter,
            perPage: Int,
        ): ObservablePostCollection = FixturePostCollection(filter, perPage)

        override fun retrieveWithEditContext(
            endpointType: PostEndpointType,
            postId: Long,
            callback: (WpRequestResult<AnyPostWithEditContext>) -> Unit,
        ): Cancellable {
            log.emit("retrievePost", "postId" to postId)
            return dispatch {
                val post = posts.firstOrNull { it.id == postId }
                if (post == null || postId in failingPostIds) {
                    callback(WpRequestResult.WpError("post_not_found"))
                } else {
                    callback(WpRequestResult.Success(post.toEntity()))
                }
            }
        }

        override fun trashPost(endpointType: PostEndpointType, postId: Long, callback: (WpRequestResult<Unit>) -> Unit): Cancellable {
            log.emit("trashPost", "postId" to postId)
            return dispatch {
                val post = posts.firstOrNull { it.id == postId }
                if (post == null || postId in failingPostIds) {
                    callback(WpRequestResult.WpError("rest_cannot_delete"))
                } else {
                    post.status = "trash"
                    callback(WpRequestResult.Success(Unit))
                }
            }
        }

        override fun deletePostPermanently(
            endpointType: PostEndpointType,
            postId: Long,
            callback: (WpRequestResult<Unit>) -> Unit,
        ): Cancellable {
            log.emit("deletePost", "postId" to postId)
            return dispatch {
                if (postId in failingPostIds || posts.none { it.id == postId }) {
                    callback(WpRequestResult.WpError("rest_cannot_delete"))
                } else {
                    posts.removeAll { it.id == postId }
                    callback(WpRequestResult.Success(Unit))
                }
            }
        }

        override fun updatePost(
            endpointType: PostEndpointType,
            postId: Long,
            status: RsPostStatus,
            callback: (WpRequestResult<Unit>) -> Unit,
        ): Cancellable {
            log.emit("updatePost", "postId" to postId, "status" to status.value)
            return dispatch {
                val post = posts.firstOrNull { it.id == postId }
                if (post == null || postId in failingPostIds) {
                    callback(WpRequestResult.WpError("rest_cannot_edit"))
                } else {
                    post.status = status.value
                    callback(WpRequestResult.Success(Unit))
                }
            }
        }

        override fun listPublishedAuthorIds(
            postType: String,
            callback: (WpRequestResult<List<Long>>) -> Unit,
        ): Cancellable {
            log.emit("fetchPublishedAuthors", "postType" to postType)
            return dispatch {
                val ids = publishedAuthorIds ?: posts
                    .filter { it.status == "publish" && it.authorId != 0L }
                    .map { it.authorId }
                    .distinct()
                callback(WpRequestResult.Success(ids))
            }
        }
    }

    private val mediaEndpoint = object : WpMediaEndpoint {
        override fun listWithEditContext(
            includeIds: List<Long>,
            perPage: Int,
            callback: (WpRequestResult<List<MediaItem>>) -> Unit,
        ): Cancellable {
            log.emit("fetchMedia", "mediaIds" to JSONArray(includeIds))
            return dispatch {
                if (includeIds.any { it in failingMediaIds } && includeIds.all { it in failingMediaIds }) {
                    callback(WpRequestResult.WpError("media_error"))
                } else {
                    val items = includeIds.mapNotNull { id ->
                        if (id in failingMediaIds) null else mediaItems[id]
                    }
                    callback(WpRequestResult.Success(items))
                }
            }
        }
    }

    private val usersEndpoint = object : WpUsersEndpoint {
        override fun listWithViewContext(
            includeIds: List<Long>,
            perPage: Int,
            callback: (WpRequestResult<List<UserItem>>) -> Unit,
        ): Cancellable {
            log.emit("fetchUsers", "userIds" to JSONArray(includeIds))
            return dispatch {
                val items = includeIds.mapNotNull { users[it] }
                callback(WpRequestResult.Success(items))
            }
        }
    }

    private val commentsEndpoint = object : WpCommentsEndpoint {
        override fun filterListWithViewContext(
            postIds: List<Long>,
            perPage: Int,
            callback: (WpRequestResult<CommentsBatchResponse>) -> Unit,
        ): Cancellable {
            if (postIds.size == 1 && perPage == 1) {
                log.emit("fetchPostCommentCount", "postId" to postIds.first())
            } else {
                log.emit("fetchCommentCounts", "postIds" to JSONArray(postIds))
            }
            return dispatch {
                if (postIds.any { it in failingCommentCountPostIds }) {
                    callback(WpRequestResult.WpError("comments_error"))
                    return@dispatch
                }
                val matching = comments.filter { it.status == "approved" && it.postId in postIds }
                val effectiveLimit = minOf(perPage, commentBatchLimit)
                val page = matching.take(effectiveLimit).map { CommentStub(it.id, it.postId) }
                callback(WpRequestResult.Success(CommentsBatchResponse(page, matching.size)))
            }
        }
    }

    override fun getService(site: SiteModel): WpService = object : WpService {
        override fun posts() = postsEndpoint
        override fun media() = mediaEndpoint
        override fun users() = usersEndpoint
        override fun comments() = commentsEndpoint
    }

    // --- StatsDataSource -----------------------------------------------------------------------------------

    override fun fetchPostViews(
        siteId: Long,
        postId: Long,
        callback: (PostViewsDataResult) -> Unit,
    ): Cancellable {
        log.emit("fetchPostViews", "siteId" to siteId, "postId" to postId)
        return dispatch {
            val count = viewCounts[postId]
            if (count != null) {
                callback(PostViewsDataResult.Success(count))
            } else {
                callback(PostViewsDataResult.Error("not_available"))
            }
        }
    }

    // --- FluxC PostStore / PostSqlUtils --------------------------------------------------------------------

    override fun getPostByRemotePostId(remotePostId: Long, site: SiteModel): PostModel? =
        fluxcPosts.firstOrNull { it.remotePostId == remotePostId && it.localSiteId == site.id }

    override fun getPostByLocalPostId(localPostId: Int): PostModel? =
        fluxcPosts.firstOrNull { it.localPostId == localPostId }

    override fun instantiatePostModel(
        site: SiteModel,
        isPage: Boolean,
        title: String,
        content: String,
        status: String,
        categoryIds: List<Long>,
        postFormat: String,
        isLocalDraft: Boolean,
    ): PostModel = PostModel(
        localPostId = nextLocalPostId++,
        localSiteId = site.id,
        remotePostId = 0L,
        title = title,
        content = content,
        status = status,
        isPage = isPage,
        isLocallyChanged = isLocalDraft,
        categoryIdList = categoryIds,
        postFormat = postFormat,
    )

    override fun insertOrUpdatePost(post: PostModel, overwriteLocalChanges: Boolean) {
        val existingIdx = fluxcPosts.indexOfFirst {
            (post.localPostId != 0 && it.localPostId == post.localPostId) ||
                (post.remotePostId != 0L && it.remotePostId == post.remotePostId && it.localSiteId == post.localSiteId)
        }
        if (existingIdx >= 0) {
            val existing = fluxcPosts[existingIdx]
            if (!existing.isLocallyChanged || overwriteLocalChanges) {
                if (post.localPostId == 0) post.localPostId = existing.localPostId
                fluxcPosts[existingIdx] = post
            }
        } else {
            if (post.localPostId == 0) post.localPostId = nextLocalPostId++
            fluxcPosts += post
        }
    }

    override fun fetchPosts(
        site: SiteModel,
        statuses: List<FluxCPostStatus>,
        offset: Int,
        number: Int,
        callback: (FluxCResult<LegacyPostsPage>) -> Unit,
    ): Cancellable {
        log.emit("fluxcFetchPosts", "statuses" to JSONArray(statuses.map { it.value }), "offset" to offset)
        return dispatch {
            val statusSet = statuses.map { it.value }.toSet()
            val matching = posts.filter { it.status in statusSet }
                .sortedWith(compareByDescending<ServerPost> { it.dateGmtMs }.thenByDescending { it.id })
            val page = matching.drop(offset).take(minOf(number, pageSize)).map { p ->
                PostModel(
                    localSiteId = site.id,
                    remotePostId = p.id,
                    title = p.title,
                    content = p.excerpt,
                    status = p.status,
                    remoteLastModified = p.modifiedGmt,
                )
            }
            callback(FluxCResult.Success(LegacyPostsPage(page, offset + page.size < matching.size)))
        }
    }

    private fun jsonLongSet(arr: JSONArray?): Set<Long> {
        if (arr == null) return emptySet()
        return (0 until arr.length()).map { arr.getLong(it) }.toSet()
    }

    private fun parseErrorCode(name: String): WpErrorCode = when (name) {
        "Unauthorized" -> WpErrorCode.Unauthorized
        "ApplicationPasswordNotFound" -> WpErrorCode.ApplicationPasswordNotFound
        "NoAuthenticatedAppPassword" -> WpErrorCode.NoAuthenticatedAppPassword
        "PostInvalidPageNumber" -> WpErrorCode.PostInvalidPageNumber
        else -> WpErrorCode.Other(name)
    }
}
