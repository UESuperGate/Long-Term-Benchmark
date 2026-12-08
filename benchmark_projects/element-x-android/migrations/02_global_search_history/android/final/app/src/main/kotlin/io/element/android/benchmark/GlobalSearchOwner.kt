/*
 * Page owner of the home screen global search: the production entry point that wires the global search
 * presenter to the session leaves, renders its state for MainActivity, and is the public observation
 * surface described in the integration contract.
 */
package io.element.android.benchmark

import android.content.Context
import io.element.android.benchmark.sdk.EffectLog
import io.element.android.benchmark.sdk.FixtureFeatureFlagService
import io.element.android.benchmark.sdk.FixtureMatrixClient
import io.element.android.benchmark.sdk.FixturePoller
import io.element.android.benchmark.sdk.FixtureSessionFiles
import io.element.android.features.home.impl.search.GlobalSearchEvent
import io.element.android.features.home.impl.search.GlobalSearchPresenter
import io.element.android.features.home.impl.search.GlobalSearchResults
import io.element.android.features.home.impl.search.GlobalSearchTarget
import io.element.android.features.home.impl.search.SearchHistoryListItem
import io.element.android.features.home.impl.search.history.DefaultSearchHistoryFileStore
import io.element.android.features.home.impl.search.history.DefaultSearchHistoryStore
import io.element.android.libraries.core.AsyncData
import io.element.android.libraries.matrix.api.RoomId
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** Navigation requests leaving the search screen, handled by the home flow. */
interface HomeNavigator {
    fun navigateToRoom(roomId: RoomId)
}

class GlobalSearchOwner(private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private val poller = FixturePoller()
    private val sessionDirectory: File get() = File(context.filesDir, "session")
    private lateinit var client: FixtureMatrixClient
    private lateinit var presenter: GlobalSearchPresenter
    private val navigator = object : HomeNavigator {
        override fun navigateToRoom(roomId: RoomId) {
            log.emit("navigateToRoom", "roomId" to roomId.value)
        }
    }

    fun mount(given: JSONObject) {
        trace += "GlobalSearchOwner.mount"
        val paths = FixtureSessionFiles.prepare(sessionDirectory, given)
        client = FixtureMatrixClient(given, log, paths)
        presenter = GlobalSearchPresenter(
            matrixClient = client,
            featureFlagService = FixtureFeatureFlagService(given.optJSONObject("featureFlags")),
            searchHistoryStore = DefaultSearchHistoryStore(DefaultSearchHistoryFileStore(client)),
            poller = poller,
        )
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "GlobalSearchOwner.$name"
        when (name) {
            "toggleSearchVisibility" -> presenter.handleEvent(GlobalSearchEvent.ToggleSearchVisibility)
            "typeQuery" -> presenter.handleEvent(GlobalSearchEvent.UpdateQuery(event.getString("query")))
            "clearQuery" -> presenter.handleEvent(GlobalSearchEvent.ClearQuery)
            "selectTarget" -> presenter.handleEvent(GlobalSearchEvent.UpdateTarget(GlobalSearchTarget.valueOf(event.getString("target"))))
            // A tap on a room or message of the search results.
            "openRoomResult", "openMessageResult" -> openSearchResult(RoomId(event.getString("roomId")))
            "submitSearch" -> presenter.handleEvent(GlobalSearchEvent.SaveQueryToHistory)
            "selectHistoryItem" -> {
                val item = historyItem(event)
                if (item is SearchHistoryListItem.Room) openSearchResult(item.roomId)
                presenter.handleEvent(GlobalSearchEvent.SearchHistoryResultSelected(item))
            }
            "removeHistoryItem" -> presenter.handleEvent(GlobalSearchEvent.RemoveSearchHistoryResult(historyItem(event)))
            "clearHistory" -> presenter.handleEvent(GlobalSearchEvent.ClearSearchHistory)
            "sdkBackfillFinished" -> {
                client.finishBackfills()
                poller.advance()
            }
            else -> throw IllegalArgumentException("Unsupported search screen event: $name")
        }
    }

    private fun openSearchResult(roomId: RoomId) {
        navigator.navigateToRoom(roomId)
        presenter.handleEvent(GlobalSearchEvent.SaveRoomToHistory(roomId))
    }

    /** The displayed history item the user interacted with. */
    private fun historyItem(event: JSONObject): SearchHistoryListItem {
        val items = (presenter.state.history as? AsyncData.Success)?.data.orEmpty()
        val wanted = if (event.getString("kind") == "query") "query:${event.getString("term")}" else "room:${event.getString("roomId")}"
        return items.firstOrNull { it.id == wanted } ?: error("history item $wanted is not displayed")
    }

    private fun historyJson(history: AsyncData<List<SearchHistoryListItem>>): JSONObject = when (history) {
        is AsyncData.Success -> JSONObject().put("status", "success").put("items", JSONArray(history.data.map { item ->
            when (item) {
                is SearchHistoryListItem.Query -> JSONObject().put("kind", "query").put("term", item.term)
                is SearchHistoryListItem.Room -> JSONObject().put("kind", "room").put("roomId", item.roomId.value).put("name", item.roomInfo.name)
            }
        }))
        is AsyncData.Loading -> JSONObject().put("status", "loading")
        AsyncData.Uninitialized -> JSONObject().put("status", "uninitialized")
    }

    fun snapshot(): JSONObject {
        val state = presenter.state
        return JSONObject()
            .put("isEnabled", state.isEnabled)
            .put("isSearchActive", state.isSearchActive)
            .put("query", state.query)
            .put("target", state.currentTarget.name)
            .put("results", resultsJson(state.results))
            .put("history", historyJson(state.history))
            .put("persistedHistory", FixtureSessionFiles.readSearchHistory(sessionDirectory))
    }

    private fun resultsJson(results: AsyncData<GlobalSearchResults>): JSONObject = when (results) {
        AsyncData.Uninitialized -> JSONObject().put("status", "uninitialized")
        is AsyncData.Loading -> JSONObject().put("status", "loading")
        is AsyncData.Success -> when (val data = results.data) {
            is GlobalSearchResults.RoomListResults -> JSONObject().put("status", "success").put("type", "rooms")
                .put("roomIds", JSONArray(data.results.map { it.id.value }))
                .put("roomItems", JSONArray(data.results.map { room ->
                    JSONObject().put("roomId", room.id.value).put("name", room.name)
                }))
            is GlobalSearchResults.MessageSearchResults -> JSONObject().put("status", "success").put("type", "messages")
                .put("eventIds", JSONArray(data.results.map { it.eventId.value }))
                .put("messageItems", JSONArray(data.results.map { msg ->
                    JSONObject()
                        .put("roomId", msg.roomId.value)
                        .put("eventId", msg.eventId.value)
                        .put("body", msg.body)
                        .put("roomName", msg.roomInfo.name)
                }))
        }
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
