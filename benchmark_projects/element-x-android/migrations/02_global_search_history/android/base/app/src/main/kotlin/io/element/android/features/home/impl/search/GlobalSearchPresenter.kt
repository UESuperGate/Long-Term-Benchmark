/*
 * Focused port of features/home/impl/.../search/{GlobalSearchEvent,GlobalSearchState,RoomListSearchDataSource,
 * GlobalSearchPresenter}.kt (Element X Android v26.09.2). The composition's LaunchedEffects are replaced by
 * explicit recomputation after each change; formatting of message bodies is reduced to the raw body.
 */
package io.element.android.features.home.impl.search

import io.element.android.libraries.core.AsyncData
import io.element.android.libraries.core.FeatureFlagService
import io.element.android.libraries.core.FeatureFlags
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MessageSearchPaginationState
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.RoomListFilter

sealed interface GlobalSearchEvent {
    /** The user typed in the search field. */
    data class UpdateQuery(val query: String) : GlobalSearchEvent
    data object ClearQuery : GlobalSearchEvent
    data object ToggleSearchVisibility : GlobalSearchEvent
    data class UpdateTarget(val target: GlobalSearchTarget) : GlobalSearchEvent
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

data class GlobalSearchState(
    val isEnabled: Boolean,
    val isSearchActive: Boolean,
    val query: String,
    val currentTarget: GlobalSearchTarget,
    val results: AsyncData<GlobalSearchResults>,
)

class RoomListSearchDataSource(client: MatrixClient) {
    private val roomList = client.roomListService.createRoomList()

    val roomSummaries: List<RoomInfo> get() = roomList.summaries

    fun setSearchQuery(searchQuery: String) {
        val filter = if (searchQuery.isBlank()) {
            RoomListFilter.None
        } else {
            RoomListFilter.NormalizedMatchRoomName(searchQuery)
        }
        roomList.updateFilter(filter)
    }
}

class GlobalSearchPresenter(
    private val matrixClient: MatrixClient,
    featureFlagService: FeatureFlagService,
) {
    private val isEnabled = featureFlagService.isFeatureEnabled(FeatureFlags.MessageSearch)
    private val roomListSearchDataSource = RoomListSearchDataSource(matrixClient)
    private val currentMessageSearch = matrixClient.messageSearchService.createMessageSearch()
    private var query = ""
    private var isSearchActive = false
    private var currentTarget = GlobalSearchTarget.ROOMS
    private var searchResults: AsyncData<GlobalSearchResults> = AsyncData.Uninitialized

    val state: GlobalSearchState
        get() = GlobalSearchState(
            isEnabled = isEnabled,
            isSearchActive = isSearchActive,
            query = query,
            currentTarget = currentTarget,
            results = searchResults,
        )

    fun handleEvent(event: GlobalSearchEvent) {
        when (event) {
            is GlobalSearchEvent.UpdateQuery -> setQuery(event.query)
            GlobalSearchEvent.ClearQuery -> setQuery("")
            GlobalSearchEvent.ToggleSearchVisibility -> {
                isSearchActive = !isSearchActive
                setQuery("")
            }
            is GlobalSearchEvent.UpdateTarget -> {
                currentTarget = event.target
                collectResults()
            }
        }
    }

    /** LaunchedEffect(queryState.text): apply the query to both searches. */
    private fun setQuery(text: String) {
        query = text
        roomListSearchDataSource.setSearchQuery(query)
        currentMessageSearch.setQuery(query)
        collectResults()
    }

    /** LaunchedEffect(currentTarget): collect the results of the current target. */
    private fun collectResults() {
        searchResults = when (currentTarget) {
            GlobalSearchTarget.ROOMS -> {
                // The room list data source always returns some values, even if the query is empty,
                // so we only want to update the search results if the query is not empty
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
}
