/*
 * Focused port of features/home/impl/.../search/{GlobalSearchEvent,GlobalSearchState,RoomListSearchDataSource,
 * GlobalSearchPresenter}.kt (Element X Android v26.10.0). The composition's effects are replaced by explicit
 * recomputation after each change; formatting of message bodies is reduced to the raw body.
 */
package io.element.android.features.home.impl.search

import io.element.android.features.home.impl.search.history.SearchHistoryResult
import io.element.android.features.home.impl.search.history.SearchHistoryStore
import io.element.android.libraries.core.AsyncData
import io.element.android.libraries.core.Cancellable
import io.element.android.libraries.core.FeatureFlagService
import io.element.android.libraries.core.FeatureFlags
import io.element.android.libraries.core.Poller
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MessageSearchPaginationState
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.RoomListFilter
import io.element.android.libraries.matrix.api.SdkPendingTask
import io.element.android.libraries.matrix.api.SearchBackfillStrategy

sealed interface GlobalSearchEvent {
    /** The user typed in the search field. */
    data class UpdateQuery(val query: String) : GlobalSearchEvent

    /** The user cleared the search query. */
    data object ClearQuery : GlobalSearchEvent

    /** The search screen visibility changed (e.g. the user opened or closed the search screen). */
    data object ToggleSearchVisibility : GlobalSearchEvent

    /** The user changed the search target (e.g. from "Rooms" to "Messages"). */
    data class UpdateTarget(val target: GlobalSearchTarget) : GlobalSearchEvent

    /** The user triggered the keyboard search action (enter key): save the current query to the search history. */
    data object SaveQueryToHistory : GlobalSearchEvent

    /** The user opened a room from the search results: save it to the search history. */
    data class SaveRoomToHistory(val roomId: RoomId) : GlobalSearchEvent

    /** The user selected a search result from the search history. */
    data class SearchHistoryResultSelected(val resultItem: SearchHistoryListItem) : GlobalSearchEvent

    /** The user removed a search history entry. */
    data class RemoveSearchHistoryResult(val result: SearchHistoryListItem) : GlobalSearchEvent

    /** The user cleared the search history. */
    data object ClearSearchHistory : GlobalSearchEvent
}

enum class GlobalSearchTarget { ROOMS, MESSAGES }

data class MessageSearchListItem(
    val roomId: RoomId,
    val eventId: EventId,
    val body: String,
    val roomInfo: RoomInfo,
)

sealed interface GlobalSearchResults {
    data class RoomListResults(val results: List<RoomInfo>) : GlobalSearchResults
    data class MessageSearchResults(val results: List<MessageSearchListItem>) : GlobalSearchResults
}

/** A single entry in the global search history, displayed in the list of recent searches. */
sealed interface SearchHistoryListItem {
    val id: String

    data class Query(val term: String) : SearchHistoryListItem {
        override val id: String = "query:$term"
    }

    data class Room(val roomId: RoomId, val roomInfo: RoomInfo) : SearchHistoryListItem {
        override val id: String = "room:${roomId.value}"
    }
}

data class GlobalSearchState(
    val isEnabled: Boolean,
    val isSearchActive: Boolean,
    val query: String,
    val currentTarget: GlobalSearchTarget,
    val results: AsyncData<GlobalSearchResults>,
    val history: AsyncData<List<SearchHistoryListItem>>,
)

class RoomListSearchDataSource(client: MatrixClient) {
    private val roomList = client.roomListService.createRoomList()

    val roomSummaries: List<RoomInfo> get() = roomList.summaries

    fun setSearchQuery(searchQuery: String, additionalFilters: RoomListFilter?) {
        val filter = if (searchQuery.isBlank()) {
            RoomListFilter.None
        } else if (additionalFilters != null) {
            RoomListFilter.all(additionalFilters, RoomListFilter.NormalizedMatchRoomName(searchQuery))
        } else {
            RoomListFilter.NormalizedMatchRoomName(searchQuery)
        }
        roomList.updateFilter(filter)
    }
}

class GlobalSearchPresenter(
    private val matrixClient: MatrixClient,
    featureFlagService: FeatureFlagService,
    private val searchHistoryStore: SearchHistoryStore,
    private val poller: Poller,
) {
    private val isEnabled = featureFlagService.isFeatureEnabled(FeatureFlags.MessageSearch)
    private val roomListSearchDataSource = RoomListSearchDataSource(matrixClient)
    private val currentMessageSearch = matrixClient.messageSearchService.createMessageSearch()
    private var query = ""
    private var isSearchActive = false
    private var currentTarget = GlobalSearchTarget.ROOMS
    private var searchResults: AsyncData<GlobalSearchResults> = AsyncData.Uninitialized
    private var searchHistory: AsyncData<List<SearchHistoryListItem>> = AsyncData.Uninitialized

    // StartSearchBackfillWhenVisible
    private var hasBackfillRun = false
    private var isBackfillEffectActive = false
    private var backfillHandle: SdkPendingTask? = null
    private var backfillJob: Cancellable? = null

    init {
        searchHistoryStore.addListener(::mapHistory)
        mapHistory(searchHistoryStore.history)
    }

    val state: GlobalSearchState
        get() = GlobalSearchState(
            isEnabled = isEnabled,
            isSearchActive = isSearchActive,
            query = query,
            currentTarget = currentTarget,
            results = searchResults,
            history = searchHistory,
        )

    private fun mapHistory(history: List<SearchHistoryResult>) {
        val mappedHistoryItems = history.mapNotNull { result ->
            when (result) {
                is SearchHistoryResult.Query -> SearchHistoryListItem.Query(term = result.term)
                is SearchHistoryResult.Room -> {
                    val roomInfo = matrixClient.getRoomInfo(result.roomId).getOrNull() ?: return@mapNotNull null
                    SearchHistoryListItem.Room(roomId = result.roomId, roomInfo = roomInfo)
                }
            }
        }
        searchHistory = AsyncData.Success(mappedHistoryItems)
    }

    fun handleEvent(event: GlobalSearchEvent) {
        when (event) {
            is GlobalSearchEvent.UpdateQuery -> setQuery(event.query)
            GlobalSearchEvent.ClearQuery -> {
                searchResults = AsyncData.Uninitialized
                setQuery("")
            }
            GlobalSearchEvent.ToggleSearchVisibility -> {
                isSearchActive = !isSearchActive
                setQuery("")
            }
            is GlobalSearchEvent.UpdateTarget -> {
                currentTarget = event.target
                collectResults()
            }
            GlobalSearchEvent.SaveQueryToHistory -> {
                val term = query
                if (term.isNotBlank()) {
                    searchHistoryStore.add(SearchHistoryResult.Query(term))
                }
            }
            is GlobalSearchEvent.SaveRoomToHistory -> searchHistoryStore.add(SearchHistoryResult.Room(event.roomId))
            is GlobalSearchEvent.SearchHistoryResultSelected -> {
                when (val item = event.resultItem) {
                    is SearchHistoryListItem.Query -> {
                        currentTarget = GlobalSearchTarget.ROOMS
                        setQuery(item.term)
                    }
                    is SearchHistoryListItem.Room -> Unit
                }
            }
            is GlobalSearchEvent.RemoveSearchHistoryResult -> {
                val currentHistory = searchHistoryStore.history
                val id = when (val item = event.result) {
                    is SearchHistoryListItem.Query -> item.term
                    is SearchHistoryListItem.Room -> item.roomId.value
                }
                val result = currentHistory.find { it.id == id } ?: return
                searchHistoryStore.remove(result)
            }
            GlobalSearchEvent.ClearSearchHistory -> searchHistoryStore.clear()
        }
        updateBackfillEffect()
    }

    /** LaunchedEffect(queryState.text): apply the query to both searches. */
    private fun setQuery(text: String) {
        query = text
        // Apply the query to the room list search, looking only for joined rooms matching the query
        roomListSearchDataSource.setSearchQuery(searchQuery = query, additionalFilters = RoomListFilter.Joined)
        // Apply the query to the message search too
        currentMessageSearch.setQuery(query)
        collectResults()
    }

    /** LaunchedEffect(currentTarget): collect the results of the current target. */
    private fun collectResults() {
        searchResults = when (currentTarget) {
            GlobalSearchTarget.ROOMS -> {
                if (query.isNotEmpty()) {
                    AsyncData.Success(GlobalSearchResults.RoomListResults(roomListSearchDataSource.roomSummaries))
                } else {
                    AsyncData.Uninitialized
                }
            }
            GlobalSearchTarget.MESSAGES -> {
                val mappedResults = currentMessageSearch.results.mapNotNull { result ->
                    val roomInfo = matrixClient.getRoomInfo(result.roomId).getOrNull() ?: return@mapNotNull null
                    MessageSearchListItem(result.roomId, result.eventId, result.body, roomInfo)
                }
                val paginationState = currentMessageSearch.paginationState
                when {
                    query.isEmpty() -> AsyncData.Uninitialized
                    mappedResults.isNotEmpty() -> AsyncData.Success(GlobalSearchResults.MessageSearchResults(mappedResults))
                    paginationState is MessageSearchPaginationState.Idle && paginationState.endReached ->
                        AsyncData.Success(GlobalSearchResults.MessageSearchResults(emptyList()))
                    paginationState is MessageSearchPaginationState.Loading -> AsyncData.Loading()
                    else -> AsyncData.Uninitialized
                }
            }
        }
    }

    /**
     * StartSearchBackfillWhenVisible: while message search is enabled, the search screen is visible and no backfill
     * completed yet, keep a foreground backfill running; dispose it (cancel polling, close the handle) otherwise.
     */
    private fun updateBackfillEffect() {
        val shouldRun = isEnabled && isSearchActive && !hasBackfillRun
        if (shouldRun && !isBackfillEffectActive) {
            isBackfillEffectActive = true
            // When we open the message search, we want to backfill the search results so that we can show more results.
            val handle = matrixClient.searchBackfillService.startSearchBackfill(SearchBackfillStrategy.FOREGROUND).getOrNull()
            if (handle != null) {
                backfillHandle = handle
                backfillJob = poller.pollWhile(intervalMs = 100, condition = { handle.isRunning() }) {
                    hasBackfillRun = true
                    updateBackfillEffect()
                }
            }
        } else if (!shouldRun && isBackfillEffectActive) {
            isBackfillEffectActive = false
            backfillJob?.cancel()
            backfillHandle?.close()
            backfillJob = null
            backfillHandle = null
        }
    }
}
