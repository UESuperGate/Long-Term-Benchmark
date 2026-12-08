package org.wikipedia.games.db

import org.wikipedia.WikipediaApp
import org.wikipedia.games.PlayTypes
import org.wikipedia.sdk.Cancellable
import org.wikipedia.sdk.DailyGameHistoryRecord
import org.wikipedia.sdk.DailyGameHistoryStore

class DailyGameHistoryDao(private val store: DailyGameHistoryStore) {
    fun findGameHistoryByDate(gameName: Int, language: String, year: Int, month: Int, day: Int): DailyGameHistory? =
        store.findGameHistoryByDate(gameName, language, year, month, day)?.toEntity()

    fun findGameHistoryByDateFlow(
        gameName: Int,
        language: String,
        year: Int,
        month: Int,
        day: Int,
        listener: (DailyGameHistory?) -> Unit
    ): Cancellable = store.observeGameHistoryByDate(gameName, language, year, month, day) { record ->
        listener(record?.toEntity())
    }

    fun getTotalGamesPlayed(gameName: Int, language: String): Int =
        store.getTotalGamesPlayed(gameName, language)

    fun getAverageScore(gameName: Int, language: String): Double? =
        store.getAverageScore(gameName, language)

    fun getGameHistory(gameName: Int, language: String): List<DailyGameHistory> =
        store.getGameHistory(gameName, language).map { it.toEntity() }

    fun getCurrentStreak(gameName: Int, language: String): Int {
        val history = getGameHistory(gameName, language)
            .filter { it.playType == PlayTypes.PLAYED_ON_SAME_DAY.ordinal }
        if (history.isEmpty()) return 0
        var streak = 0
        val today = WikipediaApp.instance.dateProvider.today()
        var expectedDay = dayIndex(today.year, today.month, today.day)
        for (record in history) {
            val recDay = dayIndex(record.year, record.month, record.day)
            if (recDay == expectedDay) {
                streak++
                expectedDay--
            } else if (recDay < expectedDay) {
                break
            }
        }
        return streak
    }

    fun upsert(dailyGameHistory: DailyGameHistory): Long =
        store.upsert(dailyGameHistory.toRecord())

    private fun dayIndex(year: Int, month: Int, day: Int): Long {
        val y = if (month <= 2) year - 1 else year
        val m = if (month <= 2) month + 9 else month - 3
        return 365L * y + y / 4 - y / 100 + y / 400 + (m * 306 + 5) / 10 + (day - 1)
    }

    private fun DailyGameHistoryRecord.toEntity() = DailyGameHistory(
        id = id,
        gameName = gameName,
        language = language,
        year = year,
        month = month,
        day = day,
        score = score,
        playType = playType,
        gameData = gameData,
        status = status,
        currentQuestionIndex = currentQuestionIndex
    )

    private fun DailyGameHistory.toRecord() = DailyGameHistoryRecord(
        id = id,
        gameName = gameName,
        language = language,
        year = year,
        month = month,
        day = day,
        score = score,
        playType = playType,
        gameData = gameData,
        status = status,
        currentQuestionIndex = currentQuestionIndex
    )
}
