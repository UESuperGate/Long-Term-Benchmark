package org.wikipedia.database

import org.wikipedia.WikipediaApp
import org.wikipedia.games.db.DailyGameHistoryDao
import org.wikipedia.sdk.DailyGameHistoryStore

data class TopicInterestEntity(
    val topicId: String,
    val title: String
)

class TopicInterestDao(private val items: List<TopicInterestEntity>) {
    fun getAllRandom(): List<TopicInterestEntity> = items
    fun hasAnyTopics(): Boolean = items.isNotEmpty()
}

class AppDatabase(
    store: DailyGameHistoryStore,
    topicInterests: List<Pair<String, String>>
) {
    private val topicDao = TopicInterestDao(topicInterests.map { TopicInterestEntity(it.first, it.second) })
    private val dailyGameDao = DailyGameHistoryDao(store)

    fun topicInterestDao(): TopicInterestDao = topicDao
    fun dailyGameHistoryDao(): DailyGameHistoryDao = dailyGameDao

    companion object {
        val instance: AppDatabase get() = WikipediaApp.instance.database
    }
}
