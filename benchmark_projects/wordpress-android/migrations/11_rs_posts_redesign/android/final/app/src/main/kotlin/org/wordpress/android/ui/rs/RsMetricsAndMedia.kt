/*
 * Focused port of ui/rs/{RsAuthorNames,RsFeaturedImages,RsViewCounts,RsCommentCountFetcher}.kt (27.7).
 */
package org.wordpress.android.ui.rs

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.PostViewsDataResult
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.StatsDataSource
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.sdk.WpServiceProvider
import org.wordpress.android.ui.rs.contentlist.ContentItemUiModel
import org.wordpress.android.ui.rs.contentlist.HERO_IMAGE_HEIGHT_DP
import org.wordpress.android.ui.rs.contentlist.RsMenuAction
import org.wordpress.android.ui.rs.contentlist.THUMBNAIL_SIZE_DP
import org.wordpress.android.ui.rs.data.FeaturedImageUrls
import org.wordpress.android.ui.rs.data.RsSiteRestClient

class RsAuthorNames<TAB>(
    private val scope: RsCollectionScope,
    private val restClient: RsSiteRestClient,
    private val postType: String,
    private val onNamesResolved: (TAB, Map<Long, String>) -> Unit,
    private val isEnabled: () -> Boolean = { true },
) {
    private val jobs = mutableMapOf<TAB, Cancellable>()
    private val pendingIds = mutableMapOf<TAB, Set<Long>>()
    private val unresolvable = mutableSetOf<Long>()
    private var cachedPublishedAuthors: List<Long>? = null
    private var hasPublishedAuthorsResult: Boolean = false
    private var hasPublishedAuthorsFailed: Boolean = false

    fun resolve(tab: TAB, site: SiteModel, items: List<ContentItemUiModel<*>>) {
        val unresolvedIds = if (isEnabled()) {
            items
                .filter { it.authorId != 0L && it.authorDisplayName == null }
                .map { it.authorId }
                .filter { it !in unresolvable }
                .distinct()
        } else {
            emptyList()
        }
        val alreadyPending = jobs[tab] != null && pendingIds[tab].orEmpty().containsAll(unresolvedIds)
        if (unresolvedIds.isEmpty() || alreadyPending) return
        val loadedAuthorIds = items.map { it.authorId }.filter { it != 0L }.toSet()

        jobs[tab]?.cancel()
        pendingIds[tab] = unresolvedIds.toSet()
        val genAtStart = scope.generation
        checkMultiAuthor(site, loadedAuthorIds) { multiAuthor ->
            if (scope.generation != genAtStart) return@checkMultiAuthor
            if (!multiAuthor) {
                jobs.remove(tab)
                return@checkMultiAuthor
            }
            var completed = false
            var handle: Cancellable? = null
            val raw = restClient.fetchUserDisplayNames(site, unresolvedIds) { names ->
                completed = true
                handle?.let {
                    scope.untrack(it)
                    if (jobs[tab] === it) jobs.remove(tab)
                }
                if (scope.generation != genAtStart) return@fetchUserDisplayNames
                unresolvable.addAll(unresolvedIds.filterNot(names::containsKey))
                if (names.isNotEmpty()) onNamesResolved(tab, names)
            }
            if (!completed) {
                handle = scope.track(raw)
                jobs[tab] = handle!!
            }
        }
    }

    private fun checkMultiAuthor(
        site: SiteModel,
        loadedAuthorIds: Set<Long>,
        callback: (Boolean) -> Unit,
    ) {
        val singleUser: Boolean? = site.isSingleUserSite
        when {
            loadedAuthorIds.size > 1 -> callback(true)
            singleUser != null -> callback(!singleUser)
            hasPublishedAuthorsResult -> {
                val ids = cachedPublishedAuthors
                callback(ids != null && (loadedAuthorIds + ids).size > 1)
            }
            else -> {
                var completed = false
                var handle: Cancellable? = null
                val raw = restClient.fetchPublishedAuthorIds(site, postType) { ids ->
                    completed = true
                    handle?.let { scope.untrack(it) }
                    if (ids == null) {
                        hasPublishedAuthorsFailed = true
                        callback(false)
                    } else {
                        cachedPublishedAuthors = ids
                        hasPublishedAuthorsResult = true
                        callback((loadedAuthorIds + ids).size > 1)
                    }
                }
                if (!completed) handle = scope.track(raw)
            }
        }
    }

    fun invalidateUnresolved() {
        unresolvable.clear()
        if (hasPublishedAuthorsFailed) {
            cachedPublishedAuthors = null
            hasPublishedAuthorsResult = false
            hasPublishedAuthorsFailed = false
        }
    }

    fun clear() {
        jobs.values.forEach { it.cancel() }
        jobs.clear()
        pendingIds.clear()
        unresolvable.clear()
    }
}

class RsFeaturedImages<TAB>(
    private val scope: RsCollectionScope,
    private val restClient: RsSiteRestClient,
    private val onImagesResolved: (TAB, Map<Long, FeaturedImageUrls>) -> Unit,
) {
    private val jobs = mutableMapOf<TAB, Cancellable>()
    private val pendingIds = mutableMapOf<TAB, Set<Long>>()
    private val unresolvable = mutableSetOf<Long>()

    fun resolve(tab: TAB, site: SiteModel, items: List<ContentItemUiModel<*>>) {
        val unresolvedIds = items
            .filter { it.featuredImage == null }
            .map { it.featuredImageId }
            .filter { it != 0L && it !in unresolvable }
            .distinct()
        if (unresolvedIds.isEmpty()) return
        if (jobs[tab] != null && pendingIds[tab].orEmpty().containsAll(unresolvedIds)) return

        jobs[tab]?.cancel()
        pendingIds[tab] = unresolvedIds.toSet()
        val genAtStart = scope.generation
        var completed = false
        var handle: Cancellable? = null
        val raw = restClient.fetchFeaturedImageUrls(site, unresolvedIds, THUMBNAIL_SIZE_DP, HERO_IMAGE_HEIGHT_DP) { images ->
            completed = true
            handle?.let {
                scope.untrack(it)
                if (jobs[tab] === it) jobs.remove(tab)
            }
            if (scope.generation != genAtStart) return@fetchFeaturedImageUrls
            unresolvable.removeAll(images.keys)
            unresolvable.addAll(unresolvedIds.filterNot(images::containsKey))
            onImagesResolved(tab, images)
        }
        if (!completed) {
            handle = scope.track(raw)
            jobs[tab] = handle!!
        }
    }

    fun <A : RsMenuAction> carryOver(
        model: ContentItemUiModel<A>,
        existing: ContentItemUiModel<*>?,
    ): ContentItemUiModel<A> = model.copy(
        featuredImage = existing?.featuredImage?.takeIf {
            model.featuredImageId != 0L && model.featuredImageId == existing.featuredImageId
        },
        isFeaturedImageUnresolvable = model.featuredImageId in unresolvable,
    )

    fun <A : RsMenuAction> withImage(
        model: ContentItemUiModel<A>,
        images: Map<Long, FeaturedImageUrls>,
    ): ContentItemUiModel<A> {
        val image = images[model.featuredImageId]
        return when {
            image != null -> model.copy(featuredImage = image, isFeaturedImageUnresolvable = false)
            model.featuredImageId in unresolvable -> model.copy(isFeaturedImageUnresolvable = true)
            else -> model
        }
    }

    fun invalidateUnresolved() {
        unresolvable.clear()
    }

    fun clear() {
        jobs.values.forEach { it.cancel() }
        jobs.clear()
        pendingIds.clear()
        unresolvable.clear()
    }
}

class RsViewCounts<TAB>(
    private val scope: RsCollectionScope,
    private val statsDataSource: StatsDataSource,
    private val visibleRows: RsVisibleRows<TAB>,
    private val onCountsChanged: (TAB, List<Long>) -> Unit,
) {
    private data class QueuedFetch<TAB>(val tab: TAB, val siteId: Long, val id: Long)

    private val cache = mutableMapOf<Long, Long?>()
    private val inFlight = mutableSetOf<Long>()
    private val queue = ArrayDeque<QueuedFetch<TAB>>()
    private val queuedIds = mutableSetOf<Long>()

    fun countFor(id: Long): Long? = cache[id]
    fun isOutstanding(id: Long): Boolean = !cache.containsKey(id)

    fun fetch(tab: TAB, siteId: Long, ids: List<Long>) {
        val wanted = ids.filter { !cache.containsKey(it) && it !in inFlight && it !in queuedIds }
        if (wanted.isEmpty()) return
        wanted.forEach { id ->
            queuedIds += id
            queue.addLast(QueuedFetch(tab, siteId, id))
        }
        drainQueue()
    }

    private fun drainQueue() {
        while (inFlight.size < MAX_CONCURRENT_VIEW_FETCHES && queue.isNotEmpty()) {
            val entry = queue.removeFirst()
            queuedIds.remove(entry.id)
            if (entry.id !in visibleRows.visible(entry.tab)) continue
            if (cache.containsKey(entry.id) || entry.id in inFlight) continue
            inFlight += entry.id
            val genAtStart = scope.generation
            var completed = false
            var handle: Cancellable? = null
            val raw = statsDataSource.fetchPostViews(entry.siteId, entry.id) { result ->
                completed = true
                handle?.let { scope.untrack(it) }
                inFlight.remove(entry.id)
                if (scope.generation != genAtStart) return@fetchPostViews
                cache[entry.id] = (result as? PostViewsDataResult.Success)?.totalViews
                onCountsChanged(entry.tab, listOf(entry.id))
                drainQueue()
            }
            if (!completed) handle = scope.track(raw)
        }
    }

    fun invalidateUnresolved() {
        cache.entries.removeAll { it.value == null }
    }

    fun clear() {
        cache.clear()
        inFlight.clear()
        queue.clear()
        queuedIds.clear()
    }

    companion object {
        private const val MAX_CONCURRENT_VIEW_FETCHES = 4
    }
}

class RsCommentCountFetcher(
    private val serviceProvider: WpServiceProvider,
) {
    fun fetchCommentCounts(
        site: SiteModel,
        postIds: List<Long>,
        callback: (Map<Long, Long>) -> Unit,
    ): Cancellable {
        if (postIds.isEmpty()) {
            callback(emptyMap())
            return Cancellable { }
        }
        var activeHandle: Cancellable? = null
        var cancelled = false
        val rootHandle = Cancellable {
            cancelled = true
            activeHandle?.cancel()
        }
        activeHandle = serviceProvider.getService(site).comments().filterListWithViewContext(
            postIds = postIds,
            perPage = BATCH_PAGE_SIZE,
        ) { result ->
            if (cancelled) return@filterListWithViewContext
            if (result !is WpRequestResult.Success) {
                callback(emptyMap())
                return@filterListWithViewContext
            }
            val comments = result.data.comments
            val total = result.data.total
            if (total != null && total > comments.size) {
                activeHandle = fetchOneByOne(site, postIds, { cancelled }, callback)
            } else {
                callback(tally(postIds, comments.map { it.postId }))
            }
        }
        return rootHandle
    }

    private fun tally(postIds: List<Long>, commentPostIds: List<Long>): Map<Long, Long> {
        val counts = postIds.associateWith { 0L }.toMutableMap()
        commentPostIds.forEach { postId ->
            counts[postId]?.let { counts[postId] = it + 1L }
        }
        return counts
    }

    private fun fetchOneByOne(
        site: SiteModel,
        postIds: List<Long>,
        isCancelled: () -> Boolean,
        callback: (Map<Long, Long>) -> Unit,
    ): Cancellable {
        val counts = mutableMapOf<Long, Long>()
        var currentHandle: Cancellable? = null
        fun next(index: Int) {
            if (isCancelled()) return
            if (index >= postIds.size) {
                callback(counts)
                return
            }
            val postId = postIds[index]
            currentHandle = serviceProvider.getService(site).comments().filterListWithViewContext(
                postIds = listOf(postId),
                perPage = SINGLE_PAGE_SIZE,
            ) { res ->
                if (isCancelled()) return@filterListWithViewContext
                if (res is WpRequestResult.Success) {
                    res.data.total?.toLong()?.let { counts[postId] = it }
                }
                next(index + 1)
            }
        }
        next(0)
        return Cancellable { currentHandle?.cancel() }
    }

    companion object {
        private const val BATCH_PAGE_SIZE = 100
        private const val SINGLE_PAGE_SIZE = 1
    }
}
