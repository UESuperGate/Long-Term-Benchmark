package org.wikipedia.games.onthisday

import org.wikipedia.database.AppDatabase
import org.wikipedia.dataclient.ServiceFactory
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.games.WikiGames
import org.wikipedia.games.db.DailyGameHistory
import org.wikipedia.sdk.LocalDateParts
import org.wikipedia.settings.Prefs
import kotlin.math.abs
import kotlin.math.max

sealed class BaseGameCardState {
    abstract val langCode: String

    data class Preview(
        override val langCode: String,
        val event1: OnThisDay.Event,
        val event2: OnThisDay.Event
    ) : BaseGameCardState()

    data class InProgress(
        override val langCode: String,
        val currentQuestion: Int
    ) : BaseGameCardState()

    data class Completed(
        override val langCode: String,
        val score: Int,
        val totalQuestions: Int
    ) : BaseGameCardState()
}

object OnThisDayGameProvider {
    private val yearRegex = Regex(".*\\b\\d{1,4}\\b.*")

    fun getGameEvents(
        wikiSite: WikiSite,
        date: LocalDateParts,
        callback: (Result<List<OnThisDay.Event>>) -> Unit
    ) {
        val currentMonth = date.month
        val currentDay = date.day
        ServiceFactory.getRest(wikiSite).getOnThisDay(currentMonth, currentDay) { result ->
            result.onSuccess { response ->
                val allEvents = response.events
                    .map { OnThisDay.fromModel(it) }
                    .filter { it.year > 0 && it.year <= date.year && !it.text.matches(yearRegex) }
                    .distinctBy { it.year }
                    .toMutableList()
                shuffleDeterministic(allEvents, (currentMonth * 100 + currentDay).toLong())
                val copy = allEvents.toList()
                val events = mutableListOf<OnThisDay.Event>()
                if (copy.isNotEmpty()) {
                    repeat(Prefs.otdGameQuestionsPerDay) { index ->
                        val event1 = if (allEvents.isNotEmpty()) allEvents.removeAt(0) else copy[index % copy.size]
                        val yearSpread = max((390 - (0.19043 * event1.year)).toInt(), 5)
                        var event2 = allEvents.find { abs(event1.year - it.year) <= yearSpread }
                        if (event2 == null && allEvents.isNotEmpty()) {
                            event2 = allEvents.minByOrNull { abs(event1.year - it.year) }
                        }
                        if (event2 == null) {
                            event2 = copy.find { it.year != event1.year }
                        }
                        if (event2 != null) {
                            events.add(event1)
                            events.add(event2)
                            allEvents.remove(event2)
                        }
                    }
                }
                callback(Result.success(events))
            }.onFailure {
                callback(Result.failure(it))
            }
        }
    }

    fun getGameState(
        wikiSite: WikiSite,
        date: LocalDateParts,
        skipLoadingEvents: Boolean = false,
        callback: (Result<BaseGameCardState>) -> Unit
    ) {
        val gameHistory = AppDatabase.instance.dailyGameHistoryDao().findGameHistoryByDate(
            gameName = WikiGames.WHICH_CAME_FIRST.ordinal,
            language = wikiSite.languageCode,
            year = date.year,
            month = date.month,
            day = date.day
        )
        if (gameHistory != null) {
            if (gameHistory.status == DailyGameHistory.GAME_COMPLETED) {
                callback(Result.success(BaseGameCardState.Completed(wikiSite.languageCode, gameHistory.score, Prefs.otdGameQuestionsPerDay)))
                return
            } else if (gameHistory.status == DailyGameHistory.GAME_IN_PROGRESS) {
                callback(Result.success(BaseGameCardState.InProgress(wikiSite.languageCode, gameHistory.currentQuestionIndex)))
                return
            }
        }
        if (skipLoadingEvents) {
            callback(Result.success(BaseGameCardState.Preview(wikiSite.languageCode, OnThisDay.Event(), OnThisDay.Event())))
            return
        }
        getGameEvents(wikiSite, date) { result ->
            result.onSuccess { events ->
                val e1 = events.getOrElse(0) { OnThisDay.Event() }
                val e2 = events.getOrElse(1) { OnThisDay.Event() }
                callback(Result.success(BaseGameCardState.Preview(wikiSite.languageCode, e1, e2)))
            }.onFailure {
                callback(Result.failure(it))
            }
        }
    }

    private fun shuffleDeterministic(list: MutableList<OnThisDay.Event>, seed: Long) {
        var state = seed and 0xFFFFFFFFL
        for (i in list.size - 1 downTo 1) {
            state = (state * 1664525L + 1013904223L) and 0xFFFFFFFFL
            val j = ((state ushr 16) % (i + 1)).toInt()
            val tmp = list[i]
            list[i] = list[j]
            list[j] = tmp
        }
    }
}
