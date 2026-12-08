package org.wikipedia.games.onthisday

import org.wikipedia.database.AppDatabase
import org.wikipedia.dataclient.ServiceFactory
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.feed.wikigames.OnThisDayCardGameState
import org.wikipedia.games.WikiGames
import org.wikipedia.games.db.DailyGameHistory
import org.wikipedia.sdk.LocalDateParts
import org.wikipedia.settings.Prefs
import kotlin.math.abs
import kotlin.math.max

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
        callback: (Result<OnThisDayCardGameState>) -> Unit
    ) {
        val dao = AppDatabase.instance.dailyGameHistoryDao()
        val gameHistory = dao.findGameHistoryByDate(
            gameName = WikiGames.WHICH_CAME_FIRST.ordinal,
            language = wikiSite.languageCode,
            year = date.year,
            month = date.month,
            day = date.day
        )

        val buildState: (List<OnThisDay.Event>) -> OnThisDayCardGameState = { events ->
            val questionIndex = when {
                gameHistory == null -> 0
                gameHistory.status == DailyGameHistory.GAME_COMPLETED -> gameHistory.currentQuestionIndex - 1
                else -> gameHistory.currentQuestionIndex
            }
            val (event1, event2) = eventPairForQuestion(events, questionIndex)
            if (gameHistory != null && gameHistory.status == DailyGameHistory.GAME_COMPLETED) {
                OnThisDayCardGameState.Completed(
                    langCode = wikiSite.languageCode,
                    score = gameHistory.score,
                    totalQuestions = Prefs.otdGameQuestionsPerDay,
                    currentStreak = dao.getCurrentStreak(WikiGames.WHICH_CAME_FIRST.ordinal, wikiSite.languageCode),
                    event1 = event1,
                    event2 = event2
                )
            } else if (gameHistory != null && gameHistory.status == DailyGameHistory.GAME_IN_PROGRESS) {
                OnThisDayCardGameState.InProgress(
                    langCode = wikiSite.languageCode,
                    currentQuestion = gameHistory.currentQuestionIndex,
                    event1 = event1,
                    event2 = event2
                )
            } else {
                OnThisDayCardGameState.Preview(
                    langCode = wikiSite.languageCode,
                    event1 = event1,
                    event2 = event2
                )
            }
        }

        if (skipLoadingEvents) {
            callback(Result.success(buildState(emptyList())))
            return
        }
        getGameEvents(wikiSite, date) { result ->
            result.onSuccess { events ->
                callback(Result.success(buildState(events)))
            }.onFailure {
                callback(Result.failure(it))
            }
        }
    }

    fun eventPairForQuestion(events: List<OnThisDay.Event>, questionIndex: Int): Pair<OnThisDay.Event, OnThisDay.Event> {
        val firstIndex = questionIndex * 2
        val secondIndex = firstIndex + 1
        if (firstIndex < 0 || secondIndex >= events.size) {
            return OnThisDay.Event() to OnThisDay.Event()
        }
        return events[firstIndex] to events[secondIndex]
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
